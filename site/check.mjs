#!/usr/bin/env node
// Checks site/dist against the site contract. Prints every problem as
// "FAIL <file>: <reason>", exits 1 on any failure, otherwise one summary
// line with counts. Node >= 22, no dependencies, no network.

import { readFileSync, readdirSync, existsSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { createSite, createAssets, parseHeaders, applyHeaders, loadRoutes, workerRuns } from './preview.mjs';

const ROOT = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.dirname(ROOT);
const DIST = path.join(ROOT, 'dist');
const ORIGIN = 'https://wanas-elmuslim.com';

const SECURITY_HEADER_NAMES = [
  'Content-Security-Policy',
  'Strict-Transport-Security',
  'X-Content-Type-Options',
  'X-Frame-Options',
  'Referrer-Policy',
  'Permissions-Policy',
  'Cross-Origin-Opener-Policy',
];

const failures = [];
const counts = {
  pages: 0,
  links: 0,
  twins: 0,
  sitemap: 0,
  appRoutes: 0,
  headerRules: 0,
};

let site = null;
let assets = null;
let files = [];
let docs = [];
const docByFile = new Map();

function fail(file, reason) {
  failures.push(`FAIL ${file}: ${reason}`);
}

// ------------------------------------------------------------- helpers

function walk(dir, base = '') {
  const out = [];
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const rel = base ? `${base}/${entry.name}` : entry.name;
    if (entry.isDirectory()) out.push(...walk(path.join(dir, entry.name), rel));
    else out.push(rel);
  }
  return out.sort();
}

function normalise(text) {
  return text.replace(/\s+/g, ' ').trim();
}

const NAMED_ENTITIES = {
  amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ',
  hellip: '…', mdash: '—', ndash: '–', laquo: '«', raquo: '»', copy: '©',
};

function decodeEntities(text) {
  return text.replace(/&(#[0-9]+|#x[0-9a-fA-F]+|[a-zA-Z][a-zA-Z0-9]*);/g, (full, body) => {
    if (body[0] === '#') {
      const code = body[1] === 'x' || body[1] === 'X'
        ? Number.parseInt(body.slice(2), 16)
        : Number.parseInt(body.slice(1), 10);
      return Number.isFinite(code) ? String.fromCodePoint(code) : full;
    }
    return Object.hasOwn(NAMED_ENTITIES, body) ? NAMED_ENTITIES[body] : full;
  });
}

// Visible text: email_off markers go (their content stays), comments,
// scripts and styles go, inline tags vanish, block tags split words,
// entities decode, whitespace collapses.
const INLINE_TAGS = new Set([
  'a', 'abbr', 'b', 'cite', 'code', 'del', 'em', 'ins', 'i', 'kbd', 'label',
  'mark', 'q', 's', 'small', 'span', 'strong', 'sub', 'sup', 'time', 'u', 'var',
]);

function visibleText(html) {
  let text = html
    // A comment takes no room on the page, so it leaves no space behind.
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/<script[\s\S]*?<\/script>/gi, ' ')
    .replace(/<style[\s\S]*?<\/style>/gi, ' ')
    .replace(/<\/?([a-zA-Z][a-zA-Z0-9-]*)\b[^>]*>/g, (tag, name) => (
      INLINE_TAGS.has(name.toLowerCase()) ? '' : ' '
    ));
  return normalise(decodeEntities(text));
}

function parseHtml(html) {
  const tags = [];
  const tagRe = /<([a-zA-Z][a-zA-Z0-9-]*)((?:"[^"]*"|'[^']*'|[^>"'])*)>/g;
  let match;
  while ((match = tagRe.exec(html))) {
    const attrs = {};
    const attrRe = /([^\s=/>]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?/g;
    let attr;
    while ((attr = attrRe.exec(match[2]))) {
      attrs[attr[1].toLowerCase()] = attr[2] ?? attr[3] ?? attr[4] ?? '';
    }
    tags.push({ name: match[1].toLowerCase(), attrs });
  }
  return tags;
}

function relTokens(tag) {
  return (tag.attrs.rel || '').toLowerCase().split(/\s+/).filter(Boolean);
}

// Path of a URL on our origin, or null when it is somewhere else.
function internalPath(url) {
  if (!url) return null;
  if (url.startsWith('/') && !url.startsWith('//')) return url;
  try {
    const parsed = new URL(url);
    if (parsed.origin === ORIGIN) return parsed.pathname + parsed.search;
  } catch {
    /* not a URL */
  }
  return null;
}

function isExternalResource(url) {
  if (!url) return false;
  if (url.startsWith('//')) return true;
  const scheme = /^([a-zA-Z][a-zA-Z0-9+.-]*):/.exec(url);
  if (!scheme) return false;
  if (scheme[1] !== 'http' && scheme[1] !== 'https') return true;
  try {
    return new URL(url).origin !== ORIGIN;
  } catch {
    return true;
  }
}

// Final status after following redirects, like a browser would.
// Pages served by the developer's server, which the worker forwards to.
const SERVER_PAGES = ['/join', '/feedback'];

async function statusOf(url) {
  let current = url.startsWith('/') ? ORIGIN + url : url;
  if (SERVER_PAGES.includes(new URL(current).pathname)) return 200;
  for (let i = 0; i < 6; i += 1) {
    const response = await site.fetch(current);
    const location = response.headers.get('location');
    if (response.status >= 300 && response.status < 400 && location) {
      current = new URL(location, current).href;
      continue;
    }
    return response.status;
  }
  return 0;
}

function truncate(text, max = 70) {
  return text.length > max ? `${text.slice(0, max)}…` : text;
}

// ------------------------------------------- markdown twin extraction

function mdToText(line) {
  let text = line.replace(/!\[[^\]]*\]\([^)]*\)/g, ' ');
  text = text.replace(/\[([^\]]*)\]\([^)]*\)/g, '$1');
  text = text.replace(/\*\*([^*]+)\*\*/g, '$1');
  text = text.replace(/`([^`]*)`/g, '$1');
  return normalise(text);
}

// The ##/### headings and paragraphs a twin contributes to the page.
function twinItems(markdown) {
  const items = [];
  let paragraph = [];
  const flush = () => {
    if (paragraph.length) {
      items.push({ kind: 'paragraph', text: mdToText(paragraph.join(' ')) });
    }
    paragraph = [];
  };
  for (const raw of markdown.split('\n')) {
    const line = raw.trim();
    if (/^#{2,3}\s+\S/.test(line)) {
      flush();
      items.push({ kind: 'heading', text: mdToText(line.replace(/^#+\s+/, '')) });
      continue;
    }
    if (!line || /^#/.test(line) || /^[-*]\s/.test(line) || /^\d+\.\s/.test(line)
      || /^\|/.test(line) || /^!\[/.test(line)) {
      flush();
      continue;
    }
    paragraph.push(line);
  }
  flush();
  return items;
}

function mdLinkTargets(text) {
  const targets = new Set();
  const linkRe = /!?\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g;
  let match;
  while ((match = linkRe.exec(text))) targets.add(match[1]);
  return [...targets];
}

// ------------------------------------------------------- file -> URL

function fileToPath(rel) {
  let urlPath = `/${rel}`;
  if (urlPath.endsWith('/index.html')) urlPath = urlPath.slice(0, -'index.html'.length);
  else if (urlPath.endsWith('.html')) urlPath = urlPath.slice(0, -'.html'.length);
  return urlPath;
}

function pathToFile(urlPath) {
  if (urlPath === '/' || urlPath === '') return 'index.html';
  if (urlPath.endsWith('/')) return `${urlPath.slice(1)}index.html`;
  if (urlPath.endsWith('.html') || urlPath.endsWith('.md') || urlPath.endsWith('.txt')
    || urlPath.endsWith('.xml')) {
    return urlPath.slice(1);
  }
  return `${urlPath.slice(1)}.html`;
}

// ------------------------------------------------------------- rules

// 1. Broken internal links: href/src/srcset, og:image, .md twins, llms*.
async function checkLinks() {
  const pending = [];
  const push = (file, url, via) => {
    if (internalPath(url) !== null) pending.push({ file, url, via });
  };
  for (const doc of docs) {
    for (const tag of doc.tags) {
      const attrs = tag.attrs;
      if (attrs.href !== undefined) push(doc.rel, decodeEntities(attrs.href), `<${tag.name} href>`);
      if (attrs.src !== undefined) push(doc.rel, decodeEntities(attrs.src), `<${tag.name} src>`);
      if (attrs.srcset !== undefined) {
        for (const part of decodeEntities(attrs.srcset).split(',')) {
          const url = part.trim().split(/\s+/)[0];
          if (url) push(doc.rel, url, `<${tag.name} srcset>`);
        }
      }
    }
    for (const meta of doc.tags) {
      if (meta.name === 'meta' && (meta.attrs.property || '').toLowerCase() === 'og:image') {
        push(doc.rel, decodeEntities(meta.attrs.content || ''), 'og:image');
      }
    }
  }
  for (const rel of files) {
    if (rel.endsWith('.md')) {
      const text = readFileSync(path.join(DIST, rel), 'utf8');
      for (const target of mdLinkTargets(text)) push(rel, decodeEntities(target), 'markdown link');
    }
    if (rel === 'llms.txt' || rel === 'llms-full.txt') {
      const text = readFileSync(path.join(DIST, rel), 'utf8');
      for (const target of mdLinkTargets(text)) push(rel, decodeEntities(target), 'markdown link');
      const bare = /https:\/\/wanas-elmuslim\.com[^\s<>"')\]]*/g;
      for (const match of text.matchAll(bare)) {
        push(rel, match[0].replace(/[.,;:]+$/, ''), 'URL line');
      }
    }
  }
  for (const item of pending) {
    counts.links += 1;
    const status = await statusOf(item.url);
    if (status !== 200) {
      fail(item.file, `broken internal link ${item.via} ${item.url} (status ${status})`);
    }
  }
}

// 2. title, meta description, canonical, noindex.
function checkHead() {
  for (const doc of docs) {
    const titles = [...doc.html.matchAll(/<title\b[^>]*>([\s\S]*?)<\/title>/gi)];
    if (titles.length === 0) fail(doc.rel, 'missing <title>');
    else if (titles.length > 1) fail(doc.rel, `duplicate <title> (${titles.length})`);
    else if (!normalise(decodeEntities(titles[0][1]))) fail(doc.rel, 'empty <title>');

    const descriptions = doc.tags.filter(
      (tag) => tag.name === 'meta' && (tag.attrs.name || '').toLowerCase() === 'description',
    );
    if (descriptions.length === 0) fail(doc.rel, 'missing meta description');
    else if (descriptions.length > 1) fail(doc.rel, `duplicate meta description (${descriptions.length})`);
    else if (!normalise(decodeEntities(descriptions[0].attrs.content || ''))) {
      fail(doc.rel, 'empty meta description');
    }

    const canonicals = doc.tags.filter((tag) => tag.name === 'link' && relTokens(tag).includes('canonical'));
    if (doc.noindex) {
      if (canonicals.length > 0) fail(doc.rel, 'noindex page has a canonical');
    } else if (canonicals.length === 0) {
      fail(doc.rel, 'indexable page without canonical');
    } else {
      if (canonicals.length > 1) fail(doc.rel, `duplicate canonical (${canonicals.length})`);
      const href = decodeEntities(canonicals[0].attrs.href || '');
      if (href !== doc.url) fail(doc.rel, `canonical ${href} != own URL ${doc.url}`);
    }
  }
}

// 3. one h1, lang/dir, img alt/width/height.
function checkStructure() {
  for (const doc of docs) {
    const h1s = doc.tags.filter((tag) => tag.name === 'h1');
    if (h1s.length !== 1) fail(doc.rel, `expected exactly one <h1>, found ${h1s.length}`);

    const htmlTag = doc.tags.find((tag) => tag.name === 'html');
    if (!htmlTag) fail(doc.rel, 'missing <html> tag');
    else {
      if (!htmlTag.attrs.lang) fail(doc.rel, '<html> without lang');
      if (!htmlTag.attrs.dir) fail(doc.rel, '<html> without dir');
    }

    for (const img of doc.tags.filter((tag) => tag.name === 'img')) {
      const missing = ['alt', 'width', 'height'].filter((name) => !(name in img.attrs));
      if (missing.length) {
        fail(doc.rel, `<img> without ${missing.join('/')} (${img.attrs.src || 'no src'})`);
      }
    }
  }
}

// 4. sitemap: every loc has a file, every indexable page is listed,
//    no noindex page is listed.
function checkSitemap() {
  const sitemapFile = 'sitemap.xml';
  if (!files.includes(sitemapFile)) {
    fail(sitemapFile, 'missing');
    return;
  }
  const xml = readFileSync(path.join(DIST, sitemapFile), 'utf8');
  const locs = [...xml.matchAll(/<loc>([\s\S]*?)<\/loc>/g)]
    .map((match) => normalise(decodeEntities(match[1])));
  counts.sitemap = locs.length;
  const locSet = new Set(locs);
  for (const loc of locs) {
    if (loc !== ORIGIN && !loc.startsWith(`${ORIGIN}/`)) {
      fail(sitemapFile, `loc not on ${ORIGIN}: ${loc}`);
      continue;
    }
    const rel = pathToFile(loc.slice(ORIGIN.length));
    if (!files.includes(rel)) {
      fail(sitemapFile, `loc without a file: ${loc}`);
      continue;
    }
    const doc = docByFile.get(rel);
    if (doc && doc.noindex) fail(sitemapFile, `noindex page in sitemap: ${loc}`);
  }
  for (const doc of docs) {
    if (!doc.noindex && !locSet.has(doc.url)) {
      fail(doc.rel, `indexable page missing from sitemap (${doc.url})`);
    }
  }
}

// 5. .md twin exists, alternate link points at it, its headings and
//    paragraphs appear in the HTML.
function checkTwins() {
  for (const doc of docs) {
    const mdRel = `${doc.rel.slice(0, -'.html'.length)}.md`;
    if (!files.includes(mdRel)) {
      fail(doc.rel, `missing .md twin ${mdRel}`);
      continue;
    }
    const alternates = doc.tags.filter(
      (tag) => tag.name === 'link'
        && relTokens(tag).includes('alternate')
        && (tag.attrs.type || '').toLowerCase() === 'text/markdown',
    );
    if (alternates.length === 0) {
      fail(doc.rel, 'missing rel="alternate" type="text/markdown" link');
    } else {
      const href = decodeEntities(alternates[0].attrs.href || '');
      if (href !== `/${mdRel}`) fail(doc.rel, `markdown alternate ${href} != /${mdRel}`);
    }

    counts.twins += 1;
    const markdown = readFileSync(path.join(DIST, mdRel), 'utf8');
    for (const item of twinItems(markdown)) {
      if (!item.text || doc.text.includes(item.text)) continue;
      fail(doc.rel, `twin ${mdRel} ${item.kind} missing from HTML: "${truncate(item.text)}"`);
    }
  }
}

// 6. JSON-LD parses and has @context.
function checkJsonLd() {
  const scriptRe = /<script\b[^>]*type\s*=\s*["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi;
  for (const doc of docs) {
    for (const match of doc.html.matchAll(scriptRe)) {
      let parsed;
      try {
        parsed = JSON.parse(match[1]);
      } catch (error) {
        fail(doc.rel, `JSON-LD does not parse: ${error.message}`);
        continue;
      }
      const hasContext = parsed && typeof parsed === 'object'
        && ('@context' in parsed
          || (Array.isArray(parsed) && parsed.every((item) => item && '@context' in item)));
      if (!hasContext) fail(doc.rel, 'JSON-LD lacks @context');
    }
  }
}

// 7. External resources and forbidden markup. External <a href> is fine.
function checkExternal() {
  const report = (file, what, url) => fail(file, `external ${what}: ${url}`);
  for (const doc of docs) {
    for (const tag of doc.tags) {
      const attrs = tag.attrs;
      // The one script is our own stage, and only on the home pages.
      const stage = /^\/assets\/js\/stage-[0-9a-f]{8}\.js$/.test(attrs.src || '')
        && ['index.html', 'en/index.html'].includes(doc.rel);
      if (tag.name === 'script' && !stage && (attrs.type || '').toLowerCase() !== 'application/ld+json') {
        fail(doc.rel, '<script> is not allowed (only application/ld+json and the home stage)');
      }
      if (tag.name === 'style') fail(doc.rel, '<style> is not allowed');
      if (tag.name === 'iframe') fail(doc.rel, '<iframe> is not allowed');
      for (const name of Object.keys(attrs)) {
        if (name === 'style') fail(doc.rel, 'style= attribute is not allowed');
        if (/^on[a-z]+$/.test(name)) fail(doc.rel, `on* attribute is not allowed: ${name}`);
      }
      if ('src' in attrs && isExternalResource(decodeEntities(attrs.src))) {
        report(doc.rel, 'resource', decodeEntities(attrs.src));
      }
      if ('srcset' in attrs) {
        for (const part of decodeEntities(attrs.srcset).split(',')) {
          const url = part.trim().split(/\s+/)[0];
          if (url && isExternalResource(url)) report(doc.rel, 'resource', url);
        }
      }
      if (tag.name === 'link' && !relTokens(tag).includes('canonical')
        && !relTokens(tag).includes('alternate')
        && isExternalResource(decodeEntities(attrs.href || ''))) {
        report(doc.rel, 'resource', decodeEntities(attrs.href));
      }
    }
    for (const meta of doc.tags) {
      if (meta.name === 'meta' && (meta.attrs.property || '').toLowerCase() === 'og:image') {
        const url = decodeEntities(meta.attrs.content || '');
        if (isExternalResource(url)) report(doc.rel, 'og:image', url);
      }
    }
  }
  for (const rel of files) {
    if (!rel.endsWith('.css')) continue;
    const css = readFileSync(path.join(DIST, rel), 'utf8');
    for (const match of css.matchAll(/url\(\s*["']?([^"')]+)["']?\s*\)/g)) {
      const url = match[1].trim();
      if (url.startsWith('#')) continue;
      if (isExternalResource(url)) report(rel, 'resource', url);
    }
    for (const match of css.matchAll(/@import\s+(?:url\(\s*)?["']([^"']+)["']/g)) {
      if (isExternalResource(match[1])) report(rel, '@import', match[1]);
    }
  }
}

// 8. App link routes: the worker's answers against the table from
//    test/web_link_test.dart, plus the Dart source's shapes and bounds.
const GOOD_PATHS = [
  '/',
  '/quran', '/quran/', '/quran/2', '/quran/2/255', '/quran/page/604',
  '/adhkar', '/adhkar/morning-evening', '/adhkar/27',
  '/prayer', '/tasbih', '/tasks', '/calendar',
  '/quran/114', '/quran/1/286', '/quran/page/1', '/adhkar/', '/quran/2/',
  '/quran/1/1?fbclid=abc&x=%00#top',
];

const BAD_PATHS = [
  '/settings', '/Quran', '/quran/0', '/quran/115', '/quran/02',
  '/quran/+2', '/quran/-2', '/quran/0x2', '/quran/٢',
  '/quran/2/287', '/quran/2/255/1', '/quran/page', '/quran/page/605',
  '/quran/99999999999999999999', '/quran//2',
  '/adhkar/%2e%2e%2fprayer', '/adhkar/a%00', '/adhkar/a:b', '/adhkar/%ff',
  `/adhkar/${'a'.repeat(33)}`,
  `/prayer?q=${'a'.repeat(600)}`,
  '/quran/999', '/quran/abc', '/quran/2/255/x', '/adhkar/a/b',
  '/prayer/x', '/open/surah',
];

function pathParts(rawPath) {
  const bare = rawPath.split(/[?#]/)[0];
  const parts = bare.split('/').slice(1);
  if (parts[parts.length - 1] === '') parts.pop();
  return parts;
}

function expectedFileFor(rawPath) {
  if (rawPath.split(/[?#]/)[0] === '/') return 'index.html';
  const parts = pathParts(rawPath);
  if (parts.length === 1) return `${parts[0]}.html`;
  if (parts[0] === 'quran' && parts[1] === 'page') return 'open/page.html';
  if (parts[0] === 'quran' && parts.length === 2) return 'open/surah.html';
  if (parts[0] === 'quran') return 'open/ayah.html';
  if (parts[0] === 'adhkar') return 'open/section.html';
  return null;
}

async function checkAppLinks() {
  const workerFile = path.join(DIST, '_worker.js');
  if (!files.includes('_worker.js')) {
    fail('_worker.js', 'missing (app link routes not checked)');
    return;
  }
  const dartFile = path.join(REPO, 'lib/app/web_link.dart');
  if (!existsSync(dartFile)) {
    fail(path.relative(REPO, dartFile), 'missing (app link routes not checked)');
    return;
  }
  const dart = readFileSync(dartFile, 'utf8');
  const workerSource = readFileSync(workerFile, 'utf8');

  const dartBounds = {
    SURAH_COUNT: Number(/const int _surahCount = (\d+);/.exec(dart)?.[1]),
    LONGEST_SURAH: Number(/const int _longestSurah = (\d+);/.exec(dart)?.[1]),
    MAX_LINK_LENGTH: Number(/const int kMaxLinkLength = (\d+);/.exec(dart)?.[1]),
  };
  const workerBounds = {
    SURAH_COUNT: Number(/const SURAH_COUNT = (\d+)/.exec(workerSource)?.[1]),
    LONGEST_SURAH: Number(/const LONGEST_SURAH = (\d+)/.exec(workerSource)?.[1]),
    MAX_LINK_LENGTH: Number(/const MAX_LINK_LENGTH = (\d+)/.exec(workerSource)?.[1]),
  };
  for (const name of Object.keys(dartBounds)) {
    if (!Number.isFinite(dartBounds[name])) fail('../lib/app/web_link.dart', `cannot parse ${name}`);
    else if (!Number.isFinite(workerBounds[name])) fail('_worker.js', `cannot parse ${name}`);
    else if (dartBounds[name] !== workerBounds[name]) {
      fail('_worker.js', `${name} ${workerBounds[name]} != Dart ${dartBounds[name]}`);
    }
  }

  // Every case pattern of switch (path) needs a good path in the table.
  // The block ends at the outer "};", not the inner switch's "_ => null".
  const switchAt = dart.indexOf('switch (path)');
  const switchEnd = switchAt === -1 ? -1 : dart.indexOf('};', switchAt);
  const patterns = switchAt === -1 || switchEnd === -1 ? [] : [...dart
    .slice(switchAt, switchEnd)
    .matchAll(/^\s*\[([^\]]*)\]\s*=>/gm)]
    .map((match) => match[1]
      .split(',')
      .map((part) => part.trim())
      .filter((part) => part.length > 0));
  if (patterns.length === 0) fail('../lib/app/web_link.dart', 'cannot parse switch (path) patterns');
  const goodParts = GOOD_PATHS.map(pathParts);
  for (const pattern of patterns) {
    const covered = goodParts.some(
      (parts) => parts.length === pattern.length
        && pattern.every((slot, index) => (
          slot.startsWith("'")
            ? parts[index] === slot.slice(1, -1)
            : /^[a-z0-9-]{1,32}$/.test(parts[index])
        )),
    );
    if (!covered) {
      fail('../lib/app/web_link.dart', `switch pattern [${pattern.join(', ')}] has no good path in the table`);
    }
  }

  let app;
  try {
    app = (await import(pathToFileURL(workerFile).href)).default;
  } catch (error) {
    fail('_worker.js', `cannot import: ${error.message}`);
    return;
  }
  if (!app || typeof app.fetch !== 'function') {
    fail('_worker.js', 'default export has no fetch()');
    return;
  }

  // The calls below go to the worker directly; wrangler.json has to send it
  // the same paths, and keep its code out of the public files.
  const workerFirst = loadRoutes();
  const served = [...SERVER_PAGES, ...SERVER_PAGES.map((page) => `${page}/done`)];
  for (const rawPath of [...GOOD_PATHS.filter((p) => p !== '/'), ...served]) {
    const { pathname } = new URL(ORIGIN + rawPath);
    if (!workerRuns(pathname, workerFirst)) fail('wrangler.json', `run_worker_first misses ${pathname}`);
  }
  for (const rel of files) {
    if (rel.endsWith('.md') && workerRuns(`/${rel}`, workerFirst)) {
      fail('wrangler.json', `run_worker_first sends the Markdown twin /${rel} to the worker`);
    }
  }
  const ignored = files.includes('.assetsignore')
    ? readFileSync(path.join(DIST, '.assetsignore'), 'utf8').split('\n')
    : [];
  if (!ignored.includes('_worker.js')) fail('.assetsignore', 'does not keep _worker.js private');

  for (const rawPath of GOOD_PATHS) {
    const res = await app.fetch(new Request(ORIGIN + rawPath), { ASSETS: assets });
    const expected = expectedFileFor(rawPath);
    const expectedFile = expected ? path.join(DIST, expected) : null;
    if (!expectedFile || !existsSync(expectedFile)) {
      fail('_worker.js', `good path ${rawPath}: expected file ${expected} missing`);
      continue;
    }
    if (res.status !== 200) {
      fail('_worker.js', `good path ${rawPath}: status ${res.status}, want 200`);
      continue;
    }
    const body = Buffer.from(await res.arrayBuffer());
    if (!body.equals(readFileSync(expectedFile))) {
      fail('_worker.js', `good path ${rawPath}: body differs from ${expected}`);
    }
    if (expected.startsWith('open/') && res.headers.get('x-robots-tag') !== 'noindex') {
      fail('_worker.js', `good path ${rawPath}: missing X-Robots-Tag: noindex`);
    }
    for (const name of SECURITY_HEADER_NAMES) {
      if (!res.headers.get(name)) {
        fail('_worker.js', `good path ${rawPath}: missing security header ${name}`);
      }
    }
    counts.appRoutes += 1;
  }

  for (const rawPath of BAD_PATHS) {
    const res = await app.fetch(new Request(ORIGIN + rawPath), { ASSETS: assets });
    if (res.status !== 404) {
      fail('_worker.js', `bad path ${rawPath}: status ${res.status}, want 404`);
    }
    counts.appRoutes += 1;
  }

  const realFetch = globalThis.fetch;
  const forwarded = [];
  globalThis.fetch = async (url, init) => {
    forwarded.push([String(url), [...init.headers.keys()].join(), init.redirect]);
    return new Response('ok');
  };
  const send = (url) => app.fetch(new Request(url, {
    method: 'POST',
    body: 'a=1',
    headers: { 'content-type': 'application/x-www-form-urlencoded', 'content-length': '3', cookie: 'x=1' },
  }), { ASSETS: assets });
  try {
    for (const [i, page] of SERVER_PAGES.entries()) {
      await send(`${ORIGIN}${page}?src=check`);
      const want = [`https://api.wanas-elmuslim.com${page}?src=check`, 'content-type', 'manual'];
      if (JSON.stringify(forwarded[i]) !== JSON.stringify(want)) {
        fail('_worker.js', `${page} not forwarded as expected: ${JSON.stringify(forwarded[i])}`);
      }
      counts.appRoutes += 1;
    }
    const moved = await send(`https://www.wanas-elmuslim.com${SERVER_PAGES[0]}`);
    if (moved.status !== 308 || moved.headers.get('location') !== ORIGIN + SERVER_PAGES[0]) {
      fail('_worker.js', `www does not move to the bare domain: ${moved.status}`);
    }
  } finally {
    globalThis.fetch = realFetch;
  }
}

// 9. _headers: at most 100 rules, every .md twin has its rule.
function checkHeaderRules() {
  if (!files.includes('_headers')) {
    fail('_headers', 'missing');
    return;
  }
  const rules = parseHeaders(readFileSync(path.join(DIST, '_headers'), 'utf8'));
  counts.headerRules = rules.length;
  if (rules.length > 100) fail('_headers', `more than 100 rules (${rules.length})`);
  for (const rel of files) {
    if (!rel.endsWith('.md')) continue;
    const headers = applyHeaders(rules, `${ORIGIN}/${rel}`);
    const type = Object.entries(headers).find(([name]) => name.toLowerCase() === 'content-type');
    if (!type || !type[1].includes('text/markdown')) {
      fail('_headers', `no Content-Type: text/markdown rule for /${rel}`);
    }
  }
}

// 10. .well-known: assetlinks.json and apple-app-site-association exist
//     exactly when config.json asks for them.
function checkWellKnown() {
  let config;
  try {
    config = JSON.parse(readFileSync(path.join(ROOT, 'config.json'), 'utf8'));
  } catch (error) {
    fail('config.json', `cannot parse: ${error.message}`);
    return;
  }
  const fingerprint = String(config.ANDROID_CERT_SHA256 || '').trim();
  const teamId = String(config.APPLE_TEAM_ID || '').trim();
  const assetlinksRel = '.well-known/assetlinks.json';
  const aasaRel = '.well-known/apple-app-site-association';
  const assetlinksExists = files.includes(assetlinksRel);
  const aasaExists = files.includes(aasaRel);

  if (fingerprint && !assetlinksExists) {
    fail(assetlinksRel, 'missing (config.json has ANDROID_CERT_SHA256)');
  } else if (!fingerprint && assetlinksExists) {
    fail(assetlinksRel, 'present but config.json has no ANDROID_CERT_SHA256');
  } else if (assetlinksExists) {
    let parsed;
    try {
      parsed = JSON.parse(readFileSync(path.join(DIST, assetlinksRel), 'utf8'));
    } catch (error) {
      fail(assetlinksRel, `does not parse: ${error.message}`);
      parsed = null;
    }
    if (parsed) {
      const entries = Array.isArray(parsed) ? parsed : [];
      // One certificate, or several separated by commas, as build.mjs reads them.
      const wanted = fingerprint.toUpperCase().split(',').map((s) => s.trim()).filter(Boolean);
      const named = entries.some((entry) => entry?.target?.package_name === 'com.wanas.elmuslim');
      const fingerprinted = entries.some((entry) => (
        entry?.target?.package_name === 'com.wanas.elmuslim'
        && Array.isArray(entry.target.sha256_cert_fingerprints)
        && wanted.every((one) => entry.target.sha256_cert_fingerprints.some(
          (value) => String(value).toUpperCase() === one,
        ))
      ));
      if (!named) fail(assetlinksRel, 'does not name com.wanas.elmuslim');
      else if (!fingerprinted) fail(assetlinksRel, `does not contain fingerprint ${fingerprint}`);
    }
  }

  if (teamId && !aasaExists) {
    fail(aasaRel, 'missing (config.json has APPLE_TEAM_ID)');
  } else if (!teamId && aasaExists) {
    fail(aasaRel, 'present but config.json has no APPLE_TEAM_ID');
  }
}

// ---------------------------------------------------------------- main

async function main() {
  if (!existsSync(DIST)) {
    console.log(`FAIL dist: ${DIST} does not exist (run node build.mjs first)`);
    process.exit(1);
  }
  files = walk(DIST);
  site = await createSite(DIST);
  assets = createAssets(DIST);

  for (const rel of files) {
    if (!rel.endsWith('.html')) continue;
    const html = readFileSync(path.join(DIST, rel), 'utf8');
    const tags = parseHtml(html);
    const robots = tags.find(
      (tag) => tag.name === 'meta' && (tag.attrs.name || '').toLowerCase() === 'robots',
    );
    const doc = {
      rel,
      html,
      tags,
      text: visibleText(html),
      url: ORIGIN + fileToPath(rel),
      noindex: Boolean(robots && /noindex/i.test(robots.attrs.content || '')),
    };
    docs.push(doc);
    docByFile.set(rel, doc);
    counts.pages += 1;
  }

  await checkLinks();
  checkHead();
  checkStructure();
  checkSitemap();
  checkTwins();
  checkJsonLd();
  checkExternal();
  await checkAppLinks();
  checkHeaderRules();
  checkWellKnown();

  if (failures.length) {
    for (const line of failures) console.log(line);
    console.log(`${failures.length} failure(s)`);
    process.exit(1);
  }
  console.log(
    `OK: ${counts.pages} pages, ${counts.links} internal links, ${counts.twins} markdown twins, `
    + `${counts.sitemap} sitemap entries, ${counts.appRoutes} app routes, ${counts.headerRules} header rules`,
  );
}

main().catch((error) => {
  console.log(`FAIL check: ${error && error.stack ? error.stack : error}`);
  process.exit(1);
});

