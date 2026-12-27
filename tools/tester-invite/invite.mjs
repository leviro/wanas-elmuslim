// Sends the "you are on the testers list" email through SpaceMail. The design
// is invite.html, plain HTML with {{PLACEHOLDERS}} that any server can fill.
// Add the address to the Play Console email list first, then send.
//
//   node --env-file=.env invite.mjs someone@gmail.com "الاسم"
//   node --env-file=.env invite.mjs someone@gmail.com "الاسم" --dry-run
//
// Or import sendInvite() from the signup server.

import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import nodemailer from 'nodemailer';

const SUPPORT = 'support@wanas-elmuslim.com';
// Where a tester on the list agrees to join. The app shows in Play only after.
const OPTIN_LINK = 'https://play.google.com/apps/testing/com.wanas.elmuslim';
const TEMPLATE = readFileSync(new URL('./invite.html', import.meta.url), 'utf8');
const EMAIL = /^[^\s@<>(),;:"\\[\]]+@[^\s@<>(),;:"\\[\]]+\.[a-z]{2,}$/i;

const escapeHtml = (text) =>
  text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

// The name comes from a public form: one line, no control characters, short.
const cleanName = (name = '') =>
  name.replace(/[\p{Cc}\p{Cf}]+/gu, ' ').trim().slice(0, 60);

export function inviteMessage({ to, name, link, optIn = OPTIN_LINK }) {
  if (!EMAIL.test(to)) throw new Error(`Invalid email address: ${to}`);
  if (!link?.startsWith('https://')) throw new Error('INVITE_LINK must be an https link');
  if (!optIn.startsWith('https://')) throw new Error('OPTIN_LINK must be an https link');
  const who = cleanName(name);
  const values = {
    GREETING: who ? `السلام عليكم ${who}،` : 'السلام عليكم،',
    EMAIL: to,
    OPTIN_LINK: optIn,
    STORE_LINK: link,
    SUPPORT,
  };

  const html = TEMPLATE.replace(/\{\{([A-Z_]+)\}\}/g, (_, key) => {
    if (!(key in values)) throw new Error(`invite.html: unknown placeholder ${key}`);
    return escapeHtml(values[key]);
  });
  const text = [
    values.GREETING,
    `أضفنا بريدك (${to}) إلى قائمة اختبار تطبيق ونس المسلم.`,
    `1. افتح الرابط من هاتفك الأندرويد بحساب Google نفسه، ثم وافق على الانضمام:\n${optIn}`,
    `2. نزّل التطبيق من Google Play:\n${link}`,
    `إذا ظهر أن التطبيق غير متاح لك، فتأكد من الحساب أو راسلنا على ${SUPPORT}.`,
  ].join('\n\n');

  return {
    to: { name: who, address: to },
    replyTo: SUPPORT,
    subject: 'دعوتك لاختبار ونس المسلم',
    text,
    html,
  };
}

function transport(env) {
  if (!env.SMTP_USER || !env.SMTP_PASS) throw new Error('Set SMTP_USER and SMTP_PASS');
  const port = Number(env.SMTP_PORT || 465);
  return nodemailer.createTransport({
    host: env.SMTP_HOST || 'mail.spacemail.com',
    port,
    secure: port === 465,
    requireTLS: true,
    auth: { user: env.SMTP_USER, pass: env.SMTP_PASS },
  });
}

export async function sendInvite({ to, name }, env = process.env) {
  const message = inviteMessage({
    to,
    name,
    link: env.INVITE_LINK,
    optIn: env.OPTIN_LINK || undefined,
  });
  return transport(env).sendMail({
    from: { name: 'ونس المسلم', address: env.MAIL_FROM || env.SMTP_USER },
    ...message,
  });
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const dryRun = process.argv.includes('--dry-run');
  const [to, name] = process.argv.slice(2).filter((arg) => arg !== '--dry-run');
  if (!to) {
    console.error('Usage: node invite.mjs <email> [name] [--dry-run]');
    process.exit(2);
  }
  if (dryRun) {
    const { INVITE_LINK: link, OPTIN_LINK: optIn } = process.env;
    console.log(inviteMessage({ to, name, link, optIn: optIn || undefined }).text);
  } else {
    const info = await sendInvite({ to, name });
    console.log(`Sent to ${to}: ${info.response}`);
  }
}
