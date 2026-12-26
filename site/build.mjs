import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  extractFaq,
  parseFrontMatter,
  parseMarkdown,
  substitutePlaceholders,
} from './lib/markdown.mjs';
import { renderPage } from './templates.mjs';

const SITE_DIR = path.dirname(fileURLToPath(import.meta.url));
const DIST_DIR = path.join(SITE_DIR, 'dist');
const ORIGIN = 'https://wanas-elmuslim.com';
const ANDROID_PACKAGE = 'com.wanas.elmuslim';
const IOS_BUNDLE_ID = 'com.wanas.elmuslim';

const SECURITY_HEADERS = {
  'Content-Security-Policy':
    "default-src 'none'; style-src 'self'; img-src 'self'; font-src 'self'; script-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  'Strict-Transport-Security': 'max-age=31536000',
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'no-referrer',
  'Permissions-Policy':
    'camera=(), microphone=(), geolocation=(), payment=(), usb=()',
  'Cross-Origin-Opener-Policy': 'same-origin',
};

const IMAGE_DIMENSIONS = {
  '/assets/img/home.webp': { width: 500, height: 1016 },
  '/assets/img/prayer.webp': { width: 500, height: 1016 },
  '/assets/img/follow-up.webp': { width: 500, height: 1016 },
  '/assets/img/adhkar.webp': { width: 500, height: 1016 },
  '/assets/img/mushaf.webp': { width: 500, height: 1016 },
  '/assets/img/tajweed.webp': { width: 500, height: 1016 },
  '/assets/img/tasbih.webp': { width: 500, height: 1016 },
  '/assets/img/calendar.webp': { width: 500, height: 1016 },
  '/assets/img/widget-prayer.webp': { width: 750, height: 330 },
  '/assets/img/widget-next.webp': { width: 330, height: 330 },
  '/assets/img/widget-tasks.webp': { width: 750, height: 540 },
  '/assets/img/widget-links.webp': { width: 750, height: 174 },
  '/assets/img/og-ar.png': { width: 1200, height: 630 },
  '/assets/img/og-en.png': { width: 1200, height: 630 },
  '/assets/img/mark.svg': { width: 64, height: 64 },
};

const WORKER_INJECT_LINE =
  'const SECURITY_HEADERS = {}; // @inject-security-headers';

const AI_BOTS = [
  'GPTBot',
  'OAI-SearchBot',
  'ChatGPT-User',
  'ClaudeBot',
  'Claude-SearchBot',
  'Claude-User',
  'PerplexityBot',
  'Perplexity-User',
  'Google-Extended',
  'Applebot-Extended',
  'CCBot',
  'meta-externalagent',
  'Amazonbot',
];

function buildManifest() {
  const pages = [];
  const pairedNames = ['index', 'privacy', 'terms', 'support', 'credits'];

  for (const name of pairedNames) {
    const arUrl = name === 'index' ? '/' : `/${name}`;
    const enUrl = name === 'index' ? '/en/' : `/en/${name}`;
    const paired = { ar: arUrl, en: enUrl };

    pages.push({
      id: `ar/${name}`,
      sourcePath: `content/ar/${name}.md`,
      htmlOut: `${name}.html`,
      mdOut: `${name}.md`,
      urlPath: arUrl,
      mdHref: `/${name}.md`,
      lang: 'ar',
      paired,
      langSwitchHref: enUrl,
      noindex: false,
      isHome: name === 'index',
      isAppSection: false,
      isTemplate: false,
      is404: false,
      llmsGroup: name === 'credits' ? 'optional' : 'ar',
    });

    pages.push({
      id: `en/${name}`,
      sourcePath: `content/en/${name}.md`,
      htmlOut: `en/${name}.html`,
      mdOut: `en/${name}.md`,
      urlPath: enUrl,
      mdHref: `/en/${name}.md`,
      lang: 'en',
      paired,
      langSwitchHref: arUrl,
      noindex: false,
      isHome: name === 'index',
      isAppSection: false,
      isTemplate: false,
      is404: false,
      llmsGroup: name === 'credits' ? 'optional' : 'en',
    });
  }

  pages.push(
    {
      id: 'ar/404',
      sourcePath: 'content/ar/404.md',
      htmlOut: '404.html',
      mdOut: '404.md',
      urlPath: '/404',
      mdHref: '/404.md',
      lang: 'ar',
      paired: null,
      langSwitchHref: '/en/',
      noindex: true,
      isHome: false,
      isAppSection: false,
      isTemplate: false,
      is404: true,
      llmsGroup: null,
    },
    {
      id: 'en/404',
      sourcePath: 'content/en/404.md',
      htmlOut: 'en/404.html',
      mdOut: 'en/404.md',
      urlPath: '/en/404',
      mdHref: '/en/404.md',
      lang: 'en',
      paired: null,
      langSwitchHref: '/',
      noindex: true,
      isHome: false,
      isAppSection: false,
      isTemplate: false,
      is404: true,
      llmsGroup: null,
    },
  );

  for (const name of ['quran', 'adhkar', 'prayer', 'tasbih', 'tasks', 'calendar']) {
    pages.push({
      id: `app/${name}`,
      sourcePath: `content/app/${name}.md`,
      htmlOut: `${name}.html`,
      mdOut: `${name}.md`,
      urlPath: `/${name}`,
      mdHref: `/${name}.md`,
      lang: 'ar',
      paired: null,
      langSwitchHref: '/en/',
      noindex: false,
      isHome: false,
      isAppSection: true,
      isTemplate: false,
      is404: false,
      llmsGroup: 'app',
    });
  }

  for (const name of ['surah', 'ayah', 'page', 'section']) {
    pages.push({
      id: `open/${name}`,
      sourcePath: `content/app/${name}.md`,
      htmlOut: `open/${name}.html`,
      mdOut: `open/${name}.md`,
      urlPath: `/open/${name}`,
      mdHref: `/open/${name}.md`,
      lang: 'ar',
      paired: null,
      langSwitchHref: '/en/',
      noindex: true,
      isHome: false,
      isAppSection: false,
      isTemplate: true,
      is404: false,
      llmsGroup: null,
    });
  }

  return pages;
}

function writeOut(relPath, content) {
  const full = path.join(DIST_DIR, relPath);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  fs.writeFileSync(full, content, 'utf8');
}

function copyDirFiles(srcDir, destDir) {
  fs.mkdirSync(destDir, { recursive: true });
  for (const entry of fs.readdirSync(srcDir, { withFileTypes: true })) {
    if (!entry.isFile()) continue;
    fs.copyFileSync(
      path.join(srcDir, entry.name),
      path.join(destDir, entry.name),
    );
  }
}

function escapeXml(str) {
  return str
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function generateRobots() {
  const lines = ['User-agent: *', 'Allow: /', ''];
  for (const bot of AI_BOTS) {
    lines.push(`User-agent: ${bot}`, 'Allow: /', '');
  }
  lines.push(`Sitemap: ${ORIGIN}/sitemap.xml`, '');
  return lines.join('\n');
}

function generateSitemap(indexablePages) {
  const entries = indexablePages.map((p) => {
    const loc = `${ORIGIN}${p.urlPath}`;
    const lines = [
      '  <url>',
      `    <loc>${escapeXml(loc)}</loc>`,
      `    <lastmod>${escapeXml(p.meta.updated)}</lastmod>`,
    ];
    if (p.paired) {
      const arUrl = `${ORIGIN}${p.paired.ar}`;
      const enUrl = `${ORIGIN}${p.paired.en}`;
      lines.push(
        `    <xhtml:link rel="alternate" hreflang="ar" href="${escapeXml(arUrl)}"/>`,
        `    <xhtml:link rel="alternate" hreflang="en" href="${escapeXml(enUrl)}"/>`,
        `    <xhtml:link rel="alternate" hreflang="x-default" href="${escapeXml(arUrl)}"/>`,
      );
    }
    lines.push('  </url>');
    return lines.join('\n');
  });

  return [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">',
    ...entries,
    '</urlset>',
    '',
  ].join('\n');
}

function generateLlmsTxt(indexablePages, config) {
  const playUrl = (config.PLAY_STORE_URL || '').trim();
  const availability = playUrl
    ? `Available on Google Play (${playUrl}).`
    : 'Not on Google Play yet (coming soon).';

  const developer = (config.DEVELOPER_NAME_EN || '').trim();
  const email = (config.CONTACT_EMAIL || '').trim();
  const owner = [developer && `- Developer: ${developer}.\n`, email && `- Contact: ${email}\n`]
    .filter(Boolean)
    .join('');

  const formatList = (group) =>
    indexablePages
      .filter((p) => p.llmsGroup === group)
      .map((p) => (group === 'app'
        ? `- [${p.meta.title}](${ORIGIN}${p.urlPath}): ${p.meta.description} ([Markdown](${ORIGIN}${p.mdHref}))`
        : `- [${p.meta.title}](${ORIGIN}${p.mdHref}): ${p.meta.description}`))
      .join('\n');

  return `# Wanas AlMuslim (ونس المسلم)

> Free, offline, open-source Android app with an Arabic interface for a Muslim's day: Quran, prayer times, adhan, adhkar, daily tasks, tasbih, and Hijri calendar.

- Platform: Android (interface in Arabic). Not available for iPhone.
${owner}- Status: ${availability}
- Privacy: works offline; no account, no server, no ads, no analytics or tracking; app data stays on the device (the phone's own backup may include it).
- Licence: code is open source under Apache-2.0 at https://github.com/leviro/wanas-elmuslim (Quran text, adhkar data, fonts, and recordings have their own licences).
- Recitation audio, translations, and tafsir are not included yet.

## Arabic pages

${formatList('ar')}

## English pages

${formatList('en')}

## App links

${formatList('app')}

## Optional

${formatList('optional')}
- [All pages in one file](${ORIGIN}/llms-full.txt): every page above as Markdown.
`;
}

function generateLlmsFull(indexablePages) {
  return (
    indexablePages
      .map((p) => `URL: ${ORIGIN}${p.urlPath}\n\n${p.mdBody.trimEnd()}`)
      .join('\n\n') + '\n'
  );
}

function generateHeaders(pages) {
  const blocks = [];

  blocks.push([
    '/*',
    ...Object.entries(SECURITY_HEADERS).map(([k, v]) => `  ${k}: ${v}`),
  ]);

  blocks.push([
    '/assets/css/*',
    '  Cache-Control: public, max-age=31536000, immutable',
  ]);

  blocks.push([
    '/assets/js/*',
    '  Cache-Control: public, max-age=31536000, immutable',
  ]);

  blocks.push([
    '/assets/fonts/*',
    '  Cache-Control: public, max-age=31536000',
  ]);

  blocks.push([
    '/assets/img/*',
    '  Cache-Control: public, max-age=86400',
  ]);

  for (const p of pages) {
    const rule = [p.mdHref, '  Content-Type: text/markdown; charset=utf-8'];
    if (p.noindex) {
      rule.push('  X-Robots-Tag: noindex');
    } else {
      rule.push(`  Link: <${ORIGIN}${p.urlPath}>; rel="canonical"`);
    }
    blocks.push(rule);
  }

  blocks.push(['/llms.txt', '  Content-Type: text/plain; charset=utf-8']);
  blocks.push(['/llms-full.txt', '  Content-Type: text/plain; charset=utf-8']);
  blocks.push([
    '/.well-known/apple-app-site-association',
    '  Content-Type: application/json',
  ]);
  blocks.push([
    'https://:project.pages.dev/*',
    '  X-Robots-Tag: noindex',
  ]);
  blocks.push([
    'https://:version.:project.pages.dev/*',
    '  X-Robots-Tag: noindex',
  ]);

  if (blocks.length > 100) {
    throw new Error(`_headers has ${blocks.length} rules (max 100)`);
  }

  return blocks.map((lines) => lines.join('\n')).join('\n\n') + '\n';
}

function generateRoutes() {
  return (
    JSON.stringify(
      {
        version: 1,
        include: [
          '/quran/*',
          '/adhkar/*',
          '/prayer/*',
          '/tasbih/*',
          '/tasks/*',
          '/calendar/*',
          '/open/*',
          '/join',
          '/join/*',
          '/feedback',
          '/feedback/*',
        ],
        exclude: ['/open/*.md'],
      },
      null,
      2,
    ) + '\n'
  );
}

function generateAssetLinks(certString) {
  const fingerprints = certString
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  for (const print of fingerprints) {
    if (!/^([0-9A-F]{2}:){31}[0-9A-F]{2}$/.test(print)) {
      throw new Error(`ANDROID_CERT_SHA256 is not 32 upper case hex pairs: ${print}`);
    }
  }
  return (
    JSON.stringify(
      [
        {
          relation: ['delegate_permission/common.handle_all_urls'],
          target: {
            namespace: 'android_app',
            package_name: ANDROID_PACKAGE,
            sha256_cert_fingerprints: fingerprints,
          },
        },
      ],
      null,
      2,
    ) + '\n'
  );
}

function generateAppleAppSiteAssociation(teamId) {
  const paths = ['quran', 'adhkar', 'prayer', 'tasbih', 'tasks', 'calendar'];
  const components = paths.flatMap((p) => [{ '/': `/${p}` }, { '/': `/${p}/*` }]);
  return (
    JSON.stringify(
      {
        applinks: {
          details: [
            {
              appIDs: [`${teamId}.${IOS_BUNDLE_ID}`],
              components,
            },
          ],
        },
      },
      null,
      2,
    ) + '\n'
  );
}

function main() {
  const release = process.argv.includes('--release');
  const configPath = path.join(SITE_DIR, 'config.json');
  const config = JSON.parse(fs.readFileSync(configPath, 'utf8'));

  if (release) {
    const missing = [];
    for (const key of ['DEVELOPER_NAME', 'DEVELOPER_NAME_EN', 'CONTACT_EMAIL']) {
      if (!(config[key] || '').trim()) missing.push(key);
    }
    if (missing.length > 0) {
      console.error(
        `Release build failed: empty config values: ${missing.join(', ')}`,
      );
      process.exit(1);
    }
  }

  fs.rmSync(DIST_DIR, { recursive: true, force: true });
  fs.mkdirSync(DIST_DIR, { recursive: true });

  const cssSource = fs.readFileSync(
    path.join(SITE_DIR, 'assets', 'style.css'),
    'utf8',
  );
  const cssHash = createHash('sha256').update(cssSource).digest('hex').slice(0, 8);
  const cssFilename = `style-${cssHash}.css`;
  writeOut(`assets/css/${cssFilename}`, cssSource);
  const cssHref = `/assets/css/${cssFilename}`;

  const jsSource = fs.readFileSync(path.join(SITE_DIR, 'assets', 'stage.js'), 'utf8');
  const jsHash = createHash('sha256').update(jsSource).digest('hex').slice(0, 8);
  const jsHref = `/assets/js/stage-${jsHash}.js`;
  writeOut(jsHref.slice(1), jsSource);

  copyDirFiles(
    path.join(SITE_DIR, 'assets', 'img'),
    path.join(DIST_DIR, 'assets', 'img'),
  );
  copyDirFiles(path.join(SITE_DIR, 'assets', 'icons'), DIST_DIR);
  copyDirFiles(
    path.join(SITE_DIR, 'assets', 'fonts'),
    path.join(DIST_DIR, 'assets', 'fonts'),
  );

  const manifest = buildManifest();
  const seenTitles = new Set();
  const seenDescriptions = new Set();
  const builtPages = [];

  for (const page of manifest) {
    const fullSource = path.join(SITE_DIR, page.sourcePath);
    const raw = fs.readFileSync(fullSource, 'utf8');
    const { meta: rawMeta, body: rawBody } = parseFrontMatter(raw, page.sourcePath);

    const meta = {
      title: substitutePlaceholders(rawMeta.title, config, page.lang, {
        forFrontMatter: true,
      }),
      description: substitutePlaceholders(rawMeta.description, config, page.lang, {
        forFrontMatter: true,
      }),
      updated: rawMeta.updated,
      skies: rawMeta.skies,
      faq: rawMeta.faq
        ? substitutePlaceholders(rawMeta.faq, config, page.lang, {
            forFrontMatter: true,
          })
        : undefined,
    };

    if (meta.title.length > 60) {
      throw new Error(
        `${page.sourcePath}: title exceeds 60 chars (${meta.title.length}): ${meta.title}`,
      );
    }
    if (seenTitles.has(meta.title)) {
      throw new Error(`${page.sourcePath}: duplicate title: ${meta.title}`);
    }
    seenTitles.add(meta.title);

    if (meta.description.length < 70 || meta.description.length > 160) {
      throw new Error(
        `${page.sourcePath}: description must be 70-160 chars (${meta.description.length}): ${meta.description}`,
      );
    }
    if (seenDescriptions.has(meta.description)) {
      throw new Error(
        `${page.sourcePath}: duplicate description: ${meta.description}`,
      );
    }
    seenDescriptions.add(meta.description);

    const mdBody = substitutePlaceholders(rawBody, config, page.lang);
    const blocks = parseMarkdown(mdBody, page.sourcePath);
    const faqItems = meta.faq ? extractFaq(blocks, meta.faq, page.sourcePath) : null;

    const built = { ...page, meta, mdBody };
    const html = renderPage({
      page: built,
      blocks,
      faqItems,
      config,
      cssHref,
      jsHref,
      imageDimensions: IMAGE_DIMENSIONS,
      origin: ORIGIN,
    });

    writeOut(page.mdOut, mdBody);
    writeOut(page.htmlOut, html);
    builtPages.push(built);
  }

  const indexablePages = builtPages.filter((p) => !p.noindex);

  writeOut('robots.txt', generateRobots());
  writeOut('sitemap.xml', generateSitemap(indexablePages));
  writeOut('llms.txt', generateLlmsTxt(indexablePages, config));
  writeOut('llms-full.txt', generateLlmsFull(indexablePages));
  writeOut('_headers', generateHeaders(builtPages));
  writeOut('_redirects', '/en /en/ 301\n');
  writeOut('_routes.json', generateRoutes());

  const androidCert = (config.ANDROID_CERT_SHA256 || '').trim();
  if (androidCert) {
    writeOut('.well-known/assetlinks.json', generateAssetLinks(androidCert));
  } else {
    console.warn('Warning: ANDROID_CERT_SHA256 is empty; assetlinks.json left out');
  }

  const appleTeamId = (config.APPLE_TEAM_ID || '').trim();
  if (appleTeamId) {
    writeOut(
      '.well-known/apple-app-site-association',
      generateAppleAppSiteAssociation(appleTeamId),
    );
  } else {
    console.warn('Warning: APPLE_TEAM_ID is empty; apple-app-site-association left out');
  }

  const workerSrc = path.join(SITE_DIR, 'worker.js');
  if (fs.existsSync(workerSrc)) {
    const workerCode = fs.readFileSync(workerSrc, 'utf8');
    if (!workerCode.includes(WORKER_INJECT_LINE)) {
      throw new Error(
        `worker.js is missing injection marker: ${WORKER_INJECT_LINE}`,
      );
    }
    const injected = workerCode.replace(
      WORKER_INJECT_LINE,
      `const SECURITY_HEADERS = ${JSON.stringify(SECURITY_HEADERS)};`,
    );
    writeOut('_worker.js', injected);
  } else {
    console.warn('Warning: site/worker.js not found; skipped dist/_worker.js');
  }

  console.log(
    `Built ${builtPages.length} pages (${indexablePages.length} indexable) into site/dist/`,
  );
}

main();
