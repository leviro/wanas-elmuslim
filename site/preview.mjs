#!/usr/bin/env node
// Local preview of site/dist with Cloudflare Pages routing: _routes.json
// decides whether dist/_worker.js runs, env.ASSETS.fetch serves the static
// side (_redirects, pretty paths, 404 fallback, _headers).
// Node >= 22, no dependencies. Binds 127.0.0.1 only.

import http from 'node:http';
import { readFileSync, existsSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const BLOCKED = new Set(['_headers', '_redirects', '_routes.json', '_worker.js']);

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8',
  '.md': 'text/markdown; charset=utf-8',
  '.xml': 'application/xml; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
};

function toURL(input) {
  if (input instanceof URL) return input;
  if (input instanceof Request) return new URL(input.url);
  return new URL(String(input));
}

function escapeRe(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function isFile(candidate) {
  try {
    return statSync(candidate).isFile();
  } catch {
    return false;
  }
}

function mimeOf(file) {
  return MIME[path.extname(file).toLowerCase()] || 'application/octet-stream';
}

// Never let a request reach outside dist.
function safeJoin(root, rel) {
  const base = path.resolve(root);
  const abs = path.resolve(base, '.' + (rel.startsWith('/') ? rel : '/' + rel));
  if (abs !== base && !abs.startsWith(base + path.sep)) return null;
  return abs;
}

// ---------------------------------------------------------------- routes

export function loadRoutes(root) {
  try {
    const parsed = JSON.parse(readFileSync(path.join(root, '_routes.json'), 'utf8'));
    return {
      include: Array.isArray(parsed.include) ? parsed.include : [],
      exclude: Array.isArray(parsed.exclude) ? parsed.exclude : [],
    };
  } catch {
    return { include: [], exclude: [] };
  }
}

function matchRoutePattern(pattern, pathname) {
  if (pattern.endsWith('/*')) {
    // A "/x/*" include also matches "/x".
    const base = pattern.slice(0, -2);
    return pathname === base || pathname.startsWith(base + '/');
  }
  if (pattern.includes('*')) {
    const re = new RegExp('^' + pattern.split('*').map(escapeRe).join('.*') + '$');
    return re.test(pathname);
  }
  return pathname === pattern;
}

// True when _routes.json says the worker handles this path.
export function workerRuns(pathname, routes) {
  const included = routes.include.some((pattern) => matchRoutePattern(pattern, pathname));
  if (!included) return false;
  return !routes.exclude.some((pattern) => matchRoutePattern(pattern, pathname));
}

// ------------------------------------------------------------- redirects

export function parseRedirects(text) {
  const rules = [];
  for (const line of text.split('\n')) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const [from, to, status] = trimmed.split(/\s+/);
    if (from && to && status && Number.isFinite(Number(status))) {
      rules.push({ from, to, status: Number(status) });
    }
  }
  return rules;
}

function loadRedirects(root) {
  try {
    return parseRedirects(readFileSync(path.join(root, '_redirects'), 'utf8'));
  } catch {
    return [];
  }
}

export function matchRedirect(pathname, redirects) {
  for (const rule of redirects) {
    if (rule.from.includes('*')) {
      const re = new RegExp('^' + rule.from.split('*').map(escapeRe).join('.*') + '$');
      if (re.test(pathname)) return rule;
    } else if (pathname === rule.from) {
      return rule;
    }
  }
  return null;
}

// ---------------------------------------------------------------- headers

function pathPatternToRegex(pattern) {
  let out = '';
  for (let i = 0; i < pattern.length; i += 1) {
    const ch = pattern[i];
    if (ch === ':') {
      const placeholder = pattern.slice(i).match(/^:[A-Za-z0-9_]+/);
      if (placeholder) {
        out += '[^/]+';
        i += placeholder[0].length - 1;
        continue;
      }
    }
    out += ch === '*' ? '.*' : escapeRe(ch);
  }
  return new RegExp(`^${out}$`);
}

function hostPatternToRegex(pattern) {
  let out = '';
  for (let i = 0; i < pattern.length; i += 1) {
    const ch = pattern[i];
    if (ch === ':') {
      const placeholder = pattern.slice(i).match(/^:[A-Za-z0-9_]+/);
      if (placeholder) {
        out += '[^/.]+';
        i += placeholder[0].length - 1;
        continue;
      }
    }
    out += ch === '*' ? '[^.]*' : escapeRe(ch);
  }
  return new RegExp(`^${out}$`);
}

// "path" rules and "https://host/path" rules, with :name placeholders and
// one "*" splat each.
export function parseHeaders(text) {
  const rules = [];
  let current = null;
  for (const line of text.split('\n')) {
    if (!line.trim() || line.trim().startsWith('#')) continue;
    if (!/^\s/.test(line)) {
      const pattern = line.trim();
      const url = pattern.match(/^(https?):\/\/([^/]+)(\/.*)?$/);
      current = url
        ? {
            scheme: url[1],
            hostRe: hostPatternToRegex(url[2]),
            pathRe: pathPatternToRegex(url[3] || '/'),
            headers: [],
          }
        : { scheme: null, hostRe: null, pathRe: pathPatternToRegex(pattern), headers: [] };
      rules.push(current);
      continue;
    }
    if (!current) continue;
    const trimmed = line.trim();
    const colon = trimmed.indexOf(':');
    if (colon < 1) continue;
    const name = trimmed.slice(0, colon);
    if (!/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.test(name)) continue;
    current.headers.push([name, trimmed.slice(colon + 1).trim()]);
  }
  return rules;
}

function loadHeaders(root) {
  try {
    return parseHeaders(readFileSync(path.join(root, '_headers'), 'utf8'));
  } catch {
    return [];
  }
}

function ruleMatches(rule, url) {
  if (rule.scheme) {
    if (url.protocol !== `${rule.scheme}:`) return false;
    if (!rule.hostRe.test(url.hostname)) return false;
  }
  return rule.pathRe.test(url.pathname);
}

// Headers from every matching rule; a repeated name joins with ", ".
// `base` fills names no rule set (Content-Type from the file extension).
export function applyHeaders(rules, input, base = {}) {
  const url = toURL(input);
  const merged = new Map();
  for (const rule of rules) {
    if (!ruleMatches(rule, url)) continue;
    for (const [name, value] of rule.headers) {
      const key = name.toLowerCase();
      const existing = merged.get(key);
      if (existing) existing.value = `${existing.value}, ${value}`;
      else merged.set(key, { name, value });
    }
  }
  for (const [name, value] of Object.entries(base)) {
    const key = name.toLowerCase();
    if (!merged.has(key)) merged.set(key, { name, value });
  }
  return Object.fromEntries([...merged.values()].map((entry) => [entry.name, entry.value]));
}

// ---------------------------------------------------------------- static

// The static side: _redirects first, then pretty paths, then the nearest
// 404.html up the tree with status 404.
export async function resolveStatic(root, input, options = {}) {
  const url = toURL(input);
  const redirects = options.redirects || loadRedirects(root);
  const rules = options.headers || loadHeaders(root);
  const headersNow = () => applyHeaders(rules, url, {});

  const redirect = matchRedirect(url.pathname, redirects);
  if (redirect) {
    const headers = headersNow();
    headers.Location = redirect.to + url.search;
    return new Response(null, { status: redirect.status, headers });
  }

  let decoded = null;
  try {
    decoded = decodeURIComponent(url.pathname);
  } catch {
    decoded = null;
  }
  if (decoded === null || decoded.includes('\0')) return notFound(root, url, rules, '/');
  const p = path.posix.normalize(decoded);
  if (BLOCKED.has(path.posix.basename(p))) return notFound(root, url, rules, p);

  const serve = (file, status) => {
    const headers = applyHeaders(rules, url, { 'Content-Type': mimeOf(file) });
    return new Response(new Uint8Array(readFileSync(file)), { status, headers });
  };
  const redirectHtml = (target) => {
    const headers = headersNow();
    headers.Location = target + url.search;
    return new Response(null, { status: 308, headers });
  };

  // /x.html -> 308 /x
  if (p.endsWith('.html')) return redirectHtml(p.slice(0, -'.html'.length));

  const abs = safeJoin(root, p);
  if (abs === null) return notFound(root, url, rules, p);

  if (p === '/' || p.endsWith('/')) {
    const index = safeJoin(root, `${p}index.html`);
    if (index && isFile(index)) return serve(index, 200);
    return notFound(root, url, rules, p);
  }
  if (isFile(abs)) return serve(abs, 200);
  const pretty = safeJoin(root, `${p}.html`);
  if (pretty && isFile(pretty)) return serve(pretty, 200);
  const dirIndex = safeJoin(root, `${p}/index.html`);
  if (dirIndex && isFile(dirIndex)) return redirectHtml(p);
  return notFound(root, url, rules, p);
}

// Nearest 404.html up the tree, status 404.
function notFound(root, url, rules, decodedPath) {
  let dir = decodedPath === '/' ? '/' : path.posix.dirname(decodedPath);
  for (;;) {
    const candidate = safeJoin(root, `${dir}/404.html`);
    if (candidate && isFile(candidate)) {
      const headers = applyHeaders(rules, url, { 'Content-Type': mimeOf(candidate) });
      return new Response(new Uint8Array(readFileSync(candidate)), { status: 404, headers });
    }
    if (dir === '/') break;
    dir = path.posix.dirname(dir);
  }
  const headers = applyHeaders(rules, url, { 'Content-Type': 'text/plain; charset=utf-8' });
  return new Response('Not Found', { status: 404, headers });
}

// ------------------------------------------------------------- bindings

// What env.ASSETS looks like to the worker.
export function createAssets(root) {
  const options = { redirects: loadRedirects(root), headers: loadHeaders(root) };
  return { fetch: (input) => resolveStatic(root, input, options) };
}

// The whole site: _routes.json decides between the worker and static.
export async function createSite(root) {
  const assets = createAssets(root);
  const routes = loadRoutes(root);
  const workerFile = path.join(root, '_worker.js');
  const worker = existsSync(workerFile)
    ? (await import(pathToFileURL(workerFile).href)).default
    : null;
  return {
    async fetch(input, init) {
      const url = toURL(input);
      if (worker && workerRuns(url.pathname, routes)) {
        const request = input instanceof Request ? input : new Request(url, init);
        return worker.fetch(request, { ASSETS: assets, APP_ORIGIN: process.env.APP_ORIGIN });
      }
      return assets.fetch(url);
    },
  };
}

// ---------------------------------------------------------------- server

async function main() {
  const root = path.join(path.dirname(fileURLToPath(import.meta.url)), 'dist');
  if (!existsSync(root)) {
    console.error(`preview: ${root} does not exist (run node build.mjs first)`);
    process.exit(1);
  }
  const port = Number(process.argv[2]) || 8788;
  const site = await createSite(root);
  const server = http.createServer(async (req, res) => {
    try {
      const url = new URL(req.url, 'http://127.0.0.1');
      const response = await site.fetch(new Request(url, { method: req.method }));
      res.writeHead(response.status, Object.fromEntries(response.headers));
      if (req.method === 'HEAD') res.end();
      else res.end(Buffer.from(await response.arrayBuffer()));
    } catch (error) {
      res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end(String(error && error.stack ? error.stack : error));
    }
  });
  server.listen(port, '127.0.0.1', () => {
    console.log(`preview: http://127.0.0.1:${port} <- ${root}`);
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main();
}
