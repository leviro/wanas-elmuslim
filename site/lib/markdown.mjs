const ARABIC_LETTER_RE = /\p{Script=Arabic}/u;
const RAW_HTML_RE = /<\/?[a-zA-Z]|<!--/;
const EMAIL_RE = /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const TABLE_SEP_RE = /^\|(?:\s*:?-{3,}:?\s*\|)+$/;
const IMAGE_LINE_RE = /^!\[([^\]]+)\]\(([^)]+)\)$/;
const UNORDERED_RE = /^- (.+)$/;
const ORDERED_RE = /^\d+\. (.+)$/;
const INDENTED_LIST_RE = /^[ \t]+(?:[-*+]|\d+\.)\s/;
const HR_RE = /^(?:-{3,}|\*{3,}|_{3,})$/;

export function escapeHtml(str) {
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

export function parseFrontMatter(rawSource, filePath) {
  const source = rawSource.replace(/\r\n/g, '\n');
  if (!source.startsWith('---\n')) {
    throw new Error(`${filePath}: missing opening front matter delimiter "---"`);
  }
  const endIdx = source.indexOf('\n---\n', 4);
  if (endIdx === -1) {
    throw new Error(`${filePath}: missing closing front matter delimiter "---"`);
  }
  const fmBlock = source.slice(4, endIdx);
  const body = source.slice(endIdx + 5).replace(/^\n+/, '').trimEnd() + '\n';
  const meta = {};
  for (const [i, line] of fmBlock.split('\n').entries()) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    const colon = trimmed.indexOf(':');
    if (colon <= 0) {
      throw new Error(`${filePath}: invalid front matter line ${i + 2}: ${line}`);
    }
    const key = trimmed.slice(0, colon).trim();
    const val = trimmed.slice(colon + 1).trim();
    if (!/^[a-z]+$/.test(key)) {
      throw new Error(`${filePath}: invalid front matter key "${key}"`);
    }
    if (key in meta) {
      throw new Error(`${filePath}: duplicate front matter key "${key}"`);
    }
    meta[key] = val;
  }
  for (const req of ['title', 'description', 'updated']) {
    if (!meta[req]) {
      throw new Error(`${filePath}: missing required front matter "${req}"`);
    }
  }
  if (!DATE_RE.test(meta.updated)) {
    throw new Error(`${filePath}: updated must be YYYY-MM-DD, got "${meta.updated}"`);
  }
  return { meta, body };
}

export function developerName(config, lang) {
  const name = lang === 'en' ? config.DEVELOPER_NAME_EN : config.DEVELOPER_NAME;
  return (name || '').trim();
}

export function substitutePlaceholders(text, config, lang, { forFrontMatter = false } = {}) {
  const devName = developerName(config, lang);
  const email = (config.CONTACT_EMAIL || '').trim();
  const playUrl = (config.PLAY_STORE_URL || '').trim();

  const devValue = devName || '[DEVELOPER_NAME]';
  const emailValue = email
    ? (forFrontMatter ? email : `[${email}](mailto:${email})`)
    : '[CONTACT_EMAIL]';
  // Until the app has a store page, visitors join the closed test instead.
  const beta = lang === 'ar' ? 'انضم للنسخة التجريبية' : 'Join the beta';
  const playValue = playUrl
    ? (forFrontMatter ? 'Google Play' : `[Google Play](${playUrl})`)
    : (forFrontMatter ? beta : `[${beta}](/join?src=site)`);

  const out = text
    .replaceAll('{{DEVELOPER_NAME}}', devValue)
    .replaceAll('{{CONTACT_EMAIL}}', emailValue)
    .replaceAll('{{PLAY_STATUS}}', playValue);

  const leftover = out.match(/\{\{[^}]+\}\}/);
  if (leftover) {
    throw new Error(`Unknown placeholder left unsubstituted: ${leftover[0]}`);
  }
  return out;
}

function splitTableRow(line, filePath, lineNo) {
  if (!line.startsWith('|') || !line.endsWith('|')) {
    throw new Error(`${filePath}:${lineNo}: malformed table row`);
  }
  return line
    .slice(1, -1)
    .split('|')
    .map((cell) => cell.trim());
}

function assertNoRawHtml(text, filePath, lineNo) {
  if (RAW_HTML_RE.test(text)) {
    throw new Error(`${filePath}:${lineNo}: raw HTML is not allowed in markdown`);
  }
}

export function parseMarkdown(mdText, filePath) {
  const lines = mdText.replace(/\r\n/g, '\n').split('\n');
  const blocks = [];
  let i = 0;
  let seenH1 = false;

  while (i < lines.length && lines[i].trim() === '') i++;
  if (i >= lines.length || !lines[i].startsWith('# ')) {
    throw new Error(`${filePath}: first line must be an "# " H1 heading`);
  }

  while (i < lines.length) {
    const raw = lines[i];
    const lineNo = i + 1;

    if (raw.trim() === '') {
      i++;
      continue;
    }

    if (/^(?:```|~~~)/.test(raw.trimStart())) {
      throw new Error(`${filePath}:${lineNo}: fenced code blocks are not allowed`);
    }
    if (/^\s*>/.test(raw)) {
      throw new Error(`${filePath}:${lineNo}: blockquotes are not allowed`);
    }
    if (INDENTED_LIST_RE.test(raw)) {
      throw new Error(`${filePath}:${lineNo}: nested lists are not allowed`);
    }
    if (/^[ \t]{2,}/.test(raw)) {
      throw new Error(`${filePath}:${lineNo}: indented blocks are not allowed`);
    }
    if (/^[*+]\s/.test(raw)) {
      throw new Error(`${filePath}:${lineNo}: use "- " for unordered lists`);
    }
    if (HR_RE.test(raw.trim())) {
      throw new Error(`${filePath}:${lineNo}: horizontal rules are not allowed in body`);
    }

    assertNoRawHtml(raw, filePath, lineNo);

    if (raw.startsWith('#')) {
      const m = raw.match(/^(#{1,6})\s+(.+)$/);
      if (!m) {
        throw new Error(`${filePath}:${lineNo}: malformed heading`);
      }
      const level = m[1].length;
      const text = m[2].trim();
      if (level > 3) {
        throw new Error(`${filePath}:${lineNo}: only #, ##, ### headings are allowed`);
      }
      if (level === 1) {
        if (seenH1) {
          throw new Error(`${filePath}:${lineNo}: only one "# " heading is allowed`);
        }
        seenH1 = true;
        blocks.push({ type: 'h1', text });
      } else if (level === 2) {
        blocks.push({ type: 'h2', text });
      } else {
        blocks.push({ type: 'h3', text });
      }
      i++;
      continue;
    }

    if (IMAGE_LINE_RE.test(raw)) {
      const images = [];
      while (i < lines.length && IMAGE_LINE_RE.test(lines[i])) {
        assertNoRawHtml(lines[i], filePath, i + 1);
        const m = lines[i].match(IMAGE_LINE_RE);
        images.push({ alt: m[1].trim(), src: m[2].trim() });
        i++;
      }
      blocks.push({ type: 'gallery', images });
      continue;
    }

    if (UNORDERED_RE.test(raw)) {
      const items = [];
      while (i < lines.length && lines[i].trim() !== '') {
        if (INDENTED_LIST_RE.test(lines[i])) {
          throw new Error(`${filePath}:${i + 1}: nested lists are not allowed`);
        }
        const m = lines[i].match(UNORDERED_RE);
        if (!m) {
          throw new Error(`${filePath}:${i + 1}: expected unordered list item "- "`);
        }
        assertNoRawHtml(lines[i], filePath, i + 1);
        items.push(m[1].trim());
        i++;
      }
      blocks.push({ type: 'ul', items });
      continue;
    }

    if (ORDERED_RE.test(raw)) {
      const items = [];
      while (i < lines.length && lines[i].trim() !== '') {
        if (INDENTED_LIST_RE.test(lines[i])) {
          throw new Error(`${filePath}:${i + 1}: nested lists are not allowed`);
        }
        const m = lines[i].match(ORDERED_RE);
        if (!m) {
          throw new Error(`${filePath}:${i + 1}: expected ordered list item "1. "`);
        }
        assertNoRawHtml(lines[i], filePath, i + 1);
        items.push(m[1].trim());
        i++;
      }
      blocks.push({ type: 'ol', items });
      continue;
    }

    if (raw.startsWith('|')) {
      const headers = splitTableRow(raw, filePath, lineNo);
      i++;
      if (i >= lines.length || !TABLE_SEP_RE.test(lines[i].trim())) {
        throw new Error(`${filePath}:${lineNo + 1}: expected pipe table separator row`);
      }
      const sepCols = splitTableRow(lines[i].trim(), filePath, i + 1);
      if (sepCols.length !== headers.length) {
        throw new Error(`${filePath}:${i + 1}: table separator column count mismatch`);
      }
      i++;
      const rows = [];
      while (i < lines.length && lines[i].trim() !== '') {
        assertNoRawHtml(lines[i], filePath, i + 1);
        const cells = splitTableRow(lines[i].trim(), filePath, i + 1);
        if (cells.length !== headers.length) {
          throw new Error(`${filePath}:${i + 1}: table row column count mismatch`);
        }
        rows.push(cells);
        i++;
      }
      if (rows.length === 0) {
        throw new Error(`${filePath}:${lineNo}: table must have at least one body row`);
      }
      blocks.push({ type: 'table', headers, rows });
      continue;
    }

    const paraLines = [];
    while (i < lines.length && lines[i].trim() !== '') {
      const cur = lines[i];
      if (
        cur.startsWith('#') ||
        cur.startsWith('|') ||
        IMAGE_LINE_RE.test(cur) ||
        UNORDERED_RE.test(cur) ||
        ORDERED_RE.test(cur) ||
        /^(?:```|~~~)/.test(cur.trimStart()) ||
        /^\s*>/.test(cur) ||
        HR_RE.test(cur.trim())
      ) {
        break;
      }
      if (/^[ \t]{2,}/.test(cur)) {
        throw new Error(`${filePath}:${i + 1}: indented lines are not allowed`);
      }
      assertNoRawHtml(cur, filePath, i + 1);
      paraLines.push(cur.trim());
      i++;
    }
    blocks.push({ type: 'p', text: paraLines.join(' ') });
  }

  return blocks;
}

function wrapEmailsInEscapedText(escaped) {
  return escaped.replace(EMAIL_RE, (m) => `<!--email_off-->${m}<!--/email_off-->`);
}

function isAllowedHref(url) {
  return (
    url.startsWith('https://') ||
    url.startsWith('http://') ||
    url.startsWith('mailto:') ||
    url.startsWith('/') ||
    url.startsWith('#')
  );
}

export function renderInline(text, filePath = '') {
  if (RAW_HTML_RE.test(text)) {
    throw new Error(`${filePath}: raw HTML is not allowed inline`);
  }
  let out = '';
  let i = 0;

  while (i < text.length) {
    if (text[i] === '`') {
      const end = text.indexOf('`', i + 1);
      if (end === -1) {
        throw new Error(`${filePath}: unclosed inline code backtick`);
      }
      const code = text.slice(i + 1, end);
      const escaped = escapeHtml(code);
      if (EMAIL_RE.test(code)) {
        EMAIL_RE.lastIndex = 0;
        out += `<!--email_off--><code>${escaped}</code><!--/email_off-->`;
      } else {
        out += `<code>${escaped}</code>`;
      }
      i = end + 1;
      continue;
    }

    if (text[i] === '!' && text[i + 1] === '[') {
      throw new Error(`${filePath}: images must be on standalone lines, not inline`);
    }

    if (text[i] === '[' && text[i + 1] !== '[') {
      const closeBracket = text.indexOf(']', i + 1);
      if (closeBracket !== -1 && text[closeBracket + 1] === '(') {
        const closeParen = text.indexOf(')', closeBracket + 2);
        if (closeParen !== -1) {
          const label = text.slice(i + 1, closeBracket);
          const url = text.slice(closeBracket + 2, closeParen).trim();
          if (!isAllowedHref(url)) {
            throw new Error(`${filePath}: disallowed link URL "${url}"`);
          }
          const isEmailLink = url.startsWith('mailto:') || EMAIL_RE.test(label);
          EMAIL_RE.lastIndex = 0;
          const labelHtml = isEmailLink
            ? escapeHtml(label)
            : renderInline(label, filePath);
          const anchor = `<a href="${escapeHtml(url)}">${labelHtml}</a>`;
          out += isEmailLink ? `<!--email_off-->${anchor}<!--/email_off-->` : anchor;
          i = closeParen + 1;
          continue;
        }
      }
    }

    if (text[i] === '*' && text[i + 1] === '*') {
      const end = text.indexOf('**', i + 2);
      if (end === -1) {
        throw new Error(`${filePath}: unclosed "**" bold marker`);
      }
      const inner = text.slice(i + 2, end);
      out += `<strong>${renderInline(inner, filePath)}</strong>`;
      i = end + 2;
      continue;
    }

    let next = text.length;
    for (const marker of ['`', '![', '[', '**']) {
      const pos = text.indexOf(marker, i + 1);
      if (pos !== -1 && pos < next) next = pos;
    }
    const chunk = text.slice(i, next);
    out += wrapEmailsInEscapedText(escapeHtml(chunk));
    i = next;
  }

  return out;
}

export function stripInlineMarkdown(text) {
  return text
    .replace(/`([^`]+)`/g, '$1')
    .replace(/\[([^\]]+)\]\(([^)]+)\)/g, '$1')
    .replace(/\*\*([^*]+)\*\*/g, '$1');
}

export function hasArabicLetter(text) {
  return ARABIC_LETTER_RE.test(text);
}

export function renderBlock(block, { lang, imageDimensions, filePath = '', paragraphClass = '', lazy = false }) {
  switch (block.type) {
    case 'h1':
      return `<h1>${renderInline(block.text, filePath)}</h1>`;
    case 'h2':
      return `<h2>${renderInline(block.text, filePath)}</h2>`;
    case 'h3':
      return `<h3>${renderInline(block.text, filePath)}</h3>`;
    case 'p': {
      const plain = stripInlineMarkdown(block.text);
      const attrs = [];
      if (paragraphClass) attrs.push(`class="${escapeHtml(paragraphClass)}"`);
      if (lang === 'ar' && !hasArabicLetter(plain)) {
        attrs.push('lang="en"', 'dir="ltr"');
      }
      const attrStr = attrs.length ? ` ${attrs.join(' ')}` : '';
      return `<p${attrStr}>${renderInline(block.text, filePath)}</p>`;
    }
    case 'ul': {
      const lis = block.items.map((item) => `<li>${renderInline(item, filePath)}</li>`).join('');
      return `<ul>${lis}</ul>`;
    }
    case 'ol': {
      const lis = block.items.map((item) => `<li>${renderInline(item, filePath)}</li>`).join('');
      return `<ol>${lis}</ol>`;
    }
    case 'table': {
      const ths = block.headers.map((h) => `<th scope="col">${renderInline(h, filePath)}</th>`).join('');
      const trs = block.rows
        .map((row) => `<tr>${row.map((c) => `<td>${renderInline(c, filePath)}</td>`).join('')}</tr>`)
        .join('');
      return `<div class="table-wrap"><table><thead><tr>${ths}</tr></thead><tbody>${trs}</tbody></table></div>`;
    }
    case 'gallery': {
      const imgs = block.images
        .map(({ alt, src }) => {
          if (!src.startsWith('/assets/img/')) {
            throw new Error(`${filePath}: image src must start with /assets/img/, got "${src}"`);
          }
          const dims = imageDimensions[src];
          if (!dims) {
            throw new Error(`${filePath}: unknown image dimensions for "${src}"`);
          }
          const loading = lazy ? ' loading="lazy"' : '';
          return `<img src="${escapeHtml(src)}" alt="${escapeHtml(alt)}" width="${dims.width}" height="${dims.height}"${loading}>`;
        })
        .join('');
      return `<div class="gallery">${imgs}</div>`;
    }
    default:
      throw new Error(`${filePath}: unknown block type "${block.type}"`);
  }
}

export function renderBlocks(blocks, opts) {
  return blocks.map((b) => renderBlock(b, opts)).join('\n');
}

export function extractFaq(blocks, faqHeading, filePath) {
  const startIdx = blocks.findIndex((b) => b.type === 'h2' && b.text === faqHeading);
  if (startIdx === -1) {
    throw new Error(`${filePath}: FAQ heading "${faqHeading}" not found`);
  }
  const items = [];
  let current = null;
  for (let i = startIdx + 1; i < blocks.length; i++) {
    const b = blocks[i];
    if (b.type === 'h2') break;
    if (b.type === 'h3') {
      if (current) items.push(current);
      current = { question: stripInlineMarkdown(b.text), parts: [] };
    } else if (current) {
      if (b.type === 'p') {
        current.parts.push(stripInlineMarkdown(b.text));
      } else if (b.type === 'ul' || b.type === 'ol') {
        current.parts.push(b.items.map(stripInlineMarkdown).join(' '));
      }
    }
  }
  if (current) items.push(current);
  if (items.length === 0) {
    throw new Error(`${filePath}: FAQ section "${faqHeading}" contains no ### questions`);
  }
  return items.map(({ question, parts }) => ({
    question,
    answer: parts.join(' ').trim(),
  }));
}
