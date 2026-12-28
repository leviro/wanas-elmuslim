import {
  developerName,
  escapeHtml,
  renderBlock,
  renderBlocks,
  stripInlineMarkdown,
} from './lib/markdown.mjs';

const GITHUB_URL = 'https://github.com/leviro/wanas-elmuslim';
const LICENSE_URL = 'https://github.com/leviro/wanas-elmuslim/blob/main/LICENSE';

const UI = {
  ar: {
    siteName: 'ونس المسلم',
    altSiteName: 'Wanas AlMuslim',
    skip: 'انتقل إلى المحتوى',
    navLabel: 'التنقل الرئيسي',
    footerNavLabel: 'روابط التذييل',
    langSwitchText: 'English',
    langSwitchLang: 'en',
    langSwitchDir: 'ltr',
    ogImageAlt: 'ونس المسلم: رفيقك اليومي للقرآن والأذكار والصلاة',
    ogLocale: 'ar_AR',
    links: {
      privacy: 'الخصوصية',
      terms: 'الشروط',
      support: 'الدعم',
      credits: 'المصادر',
      github: 'GitHub',
      markdown: 'Markdown',
    },
    footerNote: 'ونس المسلم، مجاني وكوده متاح برخصة ونس المسلم',
  },
  en: {
    siteName: 'Wanas AlMuslim',
    altSiteName: 'ونس المسلم',
    skip: 'Skip to content',
    navLabel: 'Primary navigation',
    footerNavLabel: 'Footer navigation',
    langSwitchText: 'العربية',
    langSwitchLang: 'ar',
    langSwitchDir: 'rtl',
    ogImageAlt: 'Wanas AlMuslim: A daily companion for the Quran, adhkar and prayer',
    ogLocale: 'en_US',
    links: {
      privacy: 'Privacy',
      terms: 'Terms',
      support: 'Support',
      credits: 'Credits',
      github: 'GitHub',
      markdown: 'Markdown',
    },
    footerNote: 'Wanas AlMuslim, free, with its source code available',
  },
};

function buildJsonLd({ page, h1Text, faqItems, config, origin }) {
  if (page.noindex) return null;

  const lang = page.lang;
  const ui = UI[lang];
  const canonicalUrl = `${origin}${page.urlPath}`;
  const homeUrl = lang === 'en' ? `${origin}/en/` : `${origin}/`;
  const graph = [];

  const websiteNode = {
    '@type': 'WebSite',
    '@id': `${origin}/#website`,
    url: `${origin}/`,
    name: ui.siteName,
    alternateName: ui.altSiteName,
    inLanguage: ['ar', 'en'],
  };

  if (page.isHome) {
    graph.push(websiteNode);

    const appNode = {
      '@type': 'MobileApplication',
      '@id': `${origin}/#app`,
      name: ui.siteName,
      alternateName: ui.altSiteName,
      description: page.meta.description,
      url: canonicalUrl,
      operatingSystem: 'Android',
      applicationCategory: 'LifestyleApplication',
      inLanguage: 'ar',
      isAccessibleForFree: true,
      offers: {
        '@type': 'Offer',
        price: '0',
        priceCurrency: 'USD',
      },
      image: `${origin}/icon-512.png`,
      screenshot: [
        `${origin}/assets/img/home.webp`,
        `${origin}/assets/img/prayer.webp`,
        `${origin}/assets/img/follow-up.webp`,
        `${origin}/assets/img/adhkar.webp`,
        `${origin}/assets/img/mushaf.webp`,
      ],
      license: `${origin}${lang === 'en' ? '/en' : ''}/credits`,
      sameAs: GITHUB_URL,
    };

    const devName = developerName(config, lang);
    if (devName) {
      appNode.author = {
        '@type': 'Person',
        name: devName,
      };
    }

    const playUrl = (config.PLAY_STORE_URL || '').trim();
    if (playUrl) {
      appNode.downloadUrl = playUrl;
    }

    graph.push(appNode);

    if (faqItems && faqItems.length > 0) {
      graph.push({
        '@type': 'FAQPage',
        mainEntity: faqItems.map(({ question, answer }) => ({
          '@type': 'Question',
          name: question,
          acceptedAnswer: {
            '@type': 'Answer',
            text: answer,
          },
        })),
      });
    }
  } else {
    if (!page.isAppSection) {
      graph.push(websiteNode);
    }
    graph.push({
      '@type': 'BreadcrumbList',
      itemListElement: [
        {
          '@type': 'ListItem',
          position: 1,
          name: ui.siteName,
          item: homeUrl,
        },
        {
          '@type': 'ListItem',
          position: 2,
          name: h1Text,
          item: canonicalUrl,
        },
      ],
    });
  }

  return JSON.stringify({
    '@context': 'https://schema.org',
    '@graph': graph,
  }).replace(/</g, '\\u003c');
}

const SKIES = ['dawn', 'sunrise', 'noon', 'afternoon', 'sunset', 'night'];

function renderHomeMain({ page, blocks, imageDimensions }) {
  const opts = { lang: page.lang, imageDimensions, filePath: page.sourcePath };
  const ui = UI[page.lang];

  const firstH2 = blocks.findIndex((b) => b.type === 'h2');
  const heroBlocks = firstH2 === -1 ? blocks : blocks.slice(0, firstH2);
  const restBlocks = firstH2 === -1 ? [] : blocks.slice(firstH2);

  const heroNonGallery = heroBlocks.filter((b) => b.type !== 'gallery');
  const heroGalleries = heroBlocks.filter((b) => b.type === 'gallery');

  const lastParaIdx = heroNonGallery.map((b) => b.type).lastIndexOf('p');
  const heroCopyHtml = heroNonGallery
    .map((b, idx) =>
      renderBlock(b, {
        ...opts,
        paragraphClass: b.type === 'p' && idx === lastParaIdx && lastParaIdx > 1 ? 'play-status' : (b.type === 'p' && idx === 1 ? 'hero-tagline' : ''),
      })
    )
    .join('\n');

  const heroMediaHtml = renderBlocks(heroGalleries, opts);

  const sections = [];
  for (const b of restBlocks) {
    if (b.type === 'h2') {
      sections.push({ heading: b, blocks: [] });
    } else if (sections.length > 0) {
      sections[sections.length - 1].blocks.push(b);
    }
  }

  // The first sections are chapters of one day, each under its own sky.
  const skies = (page.meta.skies || '').split(' ').filter(Boolean);
  const unknown = skies.find((sky) => !SKIES.includes(sky));
  if (unknown) throw new Error(`${page.sourcePath}: unknown sky "${unknown}"`);

  const chaptersHtml = sections
    .slice(0, skies.length)
    .map((sec, index) => {
      const media = sec.blocks.filter((b) => b.type === 'gallery');
      const copy = sec.blocks.filter((b) => b.type !== 'gallery');
      const flip = index % 2 ? ' chapter-flip' : '';
      return `<div class="page">
<section class="chapter sky-${skies[index]}${flip}">
<span class="orb" aria-hidden="true"></span>
<div class="container chapter-inner">
<div class="chapter-copy">
${renderBlock(sec.heading, opts)}
${renderBlocks(copy, opts)}
</div>
<div class="chapter-media">
${renderBlocks(media, { ...opts, lazy: true })}
</div>
</div>
</section>
</div>`;
    })
    .join('\n');

  const sectionsHtml = sections
    .slice(skies.length)
    .map((sec) => {
      const h2Html = renderBlock(sec.heading, opts);
      const isFaq = page.meta.faq && sec.heading.text === page.meta.faq;

      if (isFaq) {
        const groups = splitByH3(sec.blocks);
        const introHtml = renderBlocks(groups.intro, opts);
        const faqHtml = groups.items
          .map((item) => `<article class="faq-item">${renderBlock(item.heading, opts)}\n${renderBlocks(item.blocks, opts)}</article>`)
          .join('\n');
        return `<section class="home-section faq-section">\n${h2Html}\n${introHtml}\n<div class="faq-list">\n${faqHtml}\n</div>\n</section>`;
      }

      return `<section class="home-section">\n${h2Html}\n${renderBlocks(sec.blocks, opts)}\n</section>`;
    })
    .join('\n');

  return `<div class="sky-stack" aria-hidden="true">
<span class="sky-layer hero"></span>
${skies.map((sky) => `<span class="sky-layer sky-${sky}"></span>`).join('\n')}
<span class="stage-orb"></span>
</div>
<div class="page">
<section class="hero">
<span class="orb" aria-hidden="true"></span>
<div class="container hero-inner">
<div class="hero-copy">
<img class="hero-mark" src="/assets/img/mark.svg" alt="" width="64" height="64">
${heroCopyHtml}
</div>
<div class="hero-media">
${heroMediaHtml}
</div>
</div>
</section>
</div>
${chaptersHtml}
<div class="container home-content">
${sectionsHtml}
</div>`;
}

function splitByH3(blocks) {
  const intro = [];
  const items = [];
  for (const b of blocks) {
    if (b.type === 'h3') {
      items.push({ heading: b, blocks: [] });
    } else if (items.length === 0) {
      intro.push(b);
    } else {
      items[items.length - 1].blocks.push(b);
    }
  }
  return { intro, items };
}

export function renderPage({ page, blocks, faqItems, config, cssHref, jsHref, imageDimensions, origin }) {
  const lang = page.lang;
  const dir = lang === 'ar' ? 'rtl' : 'ltr';
  const ui = UI[lang];
  const homeHref = lang === 'en' ? '/en/' : '/';
  const basePrefix = lang === 'en' ? '/en' : '';
  const canonicalUrl = page.noindex ? null : `${origin}${page.urlPath}`;
  const ogImageUrl = `${origin}/assets/img/og-${lang}.png`;
  const h1Block = blocks.find((b) => b.type === 'h1');
  const h1Text = h1Block ? stripInlineMarkdown(h1Block.text) : page.meta.title;

  const headLines = [
    '<meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1">',
    `<title>${escapeHtml(page.meta.title)}</title>`,
    `<meta name="description" content="${escapeHtml(page.meta.description)}">`,
  ];

  if (page.noindex) {
    headLines.push('<meta name="robots" content="noindex">');
  } else {
    headLines.push(`<link rel="canonical" href="${escapeHtml(canonicalUrl)}">`);
  }

  if (page.paired) {
    const arUrl = `${origin}${page.paired.ar}`;
    const enUrl = `${origin}${page.paired.en}`;
    headLines.push(
      `<link rel="alternate" hreflang="ar" href="${escapeHtml(arUrl)}">`,
      `<link rel="alternate" hreflang="en" href="${escapeHtml(enUrl)}">`,
      `<link rel="alternate" hreflang="x-default" href="${escapeHtml(arUrl)}">`,
    );
  }

  headLines.push(
    `<link rel="alternate" type="text/markdown" href="${escapeHtml(page.mdHref)}">`,
    '<link rel="icon" href="/favicon.svg" type="image/svg+xml">',
    '<link rel="icon" href="/favicon.ico" sizes="48x48">',
    '<link rel="apple-touch-icon" href="/apple-touch-icon.png">',
    '<meta name="theme-color" content="#F5F2EA" media="(prefers-color-scheme: light)">',
    '<meta name="theme-color" content="#0C1429" media="(prefers-color-scheme: dark)">',
    `<link rel="stylesheet" href="${escapeHtml(cssHref)}">`,
    '<meta property="og:type" content="website">',
    `<meta property="og:title" content="${escapeHtml(page.meta.title)}">`,
    `<meta property="og:description" content="${escapeHtml(page.meta.description)}">`,
  );

  if (canonicalUrl) {
    headLines.push(`<meta property="og:url" content="${escapeHtml(canonicalUrl)}">`);
  }

  headLines.push(
    `<meta property="og:image" content="${escapeHtml(ogImageUrl)}">`,
    '<meta property="og:image:width" content="1200">',
    '<meta property="og:image:height" content="630">',
    `<meta property="og:image:alt" content="${escapeHtml(ui.ogImageAlt)}">`,
    `<meta property="og:locale" content="${ui.ogLocale}">`,
    `<meta property="og:site_name" content="${escapeHtml(ui.siteName)}">`,
    '<meta name="twitter:card" content="summary_large_image">',
  );

  if (page.isHome) {
    headLines.push(`<script src="${escapeHtml(jsHref)}" defer></script>`);
  }

  const jsonLd = buildJsonLd({ page, h1Text, faqItems, config, origin });
  if (jsonLd) {
    headLines.push(`<script type="application/ld+json">${jsonLd}</script>`);
  }

  const mainContent = page.isHome
    ? renderHomeMain({ page, blocks, imageDimensions })
    : `<div class="container"><article class="${page.isAppSection || page.isTemplate ? 'prose app-card' : 'prose'}">\n${renderBlocks(blocks, { lang, imageDimensions, filePath: page.sourcePath })}\n</article></div>`;

  const footerLinks = [
    { href: `${basePrefix}/privacy`, label: ui.links.privacy },
    { href: `${basePrefix}/terms`, label: ui.links.terms },
    { href: `${basePrefix}/support`, label: ui.links.support },
    { href: `${basePrefix}/credits`, label: ui.links.credits },
    { href: GITHUB_URL, label: ui.links.github },
    { href: page.mdHref, label: ui.links.markdown },
  ]
    .map((l) => `<a href="${escapeHtml(l.href)}">${escapeHtml(l.label)}</a>`)
    .join('\n');

  return `<!DOCTYPE html>
<html lang="${lang}" dir="${dir}">
<head>
${headLines.join('\n')}
</head>
<body>
<a class="skip-link" href="#main">${escapeHtml(ui.skip)}</a>
<header class="site-header">
<div class="container header-inner">
<a class="brand" href="${homeHref}">
<img src="/assets/img/mark.svg" alt="" width="36" height="36">
<span>${escapeHtml(ui.siteName)}</span>
</a>
<nav class="header-nav" aria-label="${escapeHtml(ui.navLabel)}">
<a class="lang-switch" href="${escapeHtml(page.langSwitchHref)}" lang="${ui.langSwitchLang}" dir="${ui.langSwitchDir}">${escapeHtml(ui.langSwitchText)}</a>
</nav>
</div>
</header>
<main id="main">
${mainContent}
</main>
<footer class="site-footer">
<div class="container footer-inner">
<nav class="footer-nav" aria-label="${escapeHtml(ui.footerNavLabel)}">
${footerLinks}
</nav>
<p class="footer-note">${escapeHtml(ui.footerNote)}</p>
</div>
</footer>
</body>
</html>
`;
}
