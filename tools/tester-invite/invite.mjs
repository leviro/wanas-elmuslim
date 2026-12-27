// Sends the "you are on the testers list" email through SpaceMail.
// Add the address to the Play Console email list first, then send.
//
//   node --env-file=.env invite.mjs someone@gmail.com "الاسم"
//   node --env-file=.env invite.mjs someone@gmail.com "الاسم" --dry-run
//
// Or import sendInvite() from the signup server.

import { pathToFileURL } from 'node:url';
import nodemailer from 'nodemailer';

const SUPPORT = 'support@wanas-elmuslim.com';
const EMAIL = /^[^\s@<>(),;:"\\[\]]+@[^\s@<>(),;:"\\[\]]+\.[a-z]{2,}$/i;

const escapeHtml = (text) =>
  text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

// The name comes from a public form: one line, no control characters, short.
const cleanName = (name = '') =>
  name.replace(/[\p{Cc}\p{Cf}]+/gu, ' ').trim().slice(0, 60);

export function inviteMessage({ to, name, link }) {
  if (!EMAIL.test(to)) throw new Error(`Invalid email address: ${to}`);
  if (!link?.startsWith('https://')) throw new Error('INVITE_LINK must be an https link');
  const who = cleanName(name);
  const hello = who ? `السلام عليكم ${who}،` : 'السلام عليكم،';
  const added = 'أضفنا بريدك إلى قائمة اختبار تطبيق ونس المسلم.';
  const steps = [
    `افتح الرابط من هاتفك الأندرويد بحساب Google نفسه: ${to}`,
    'وافق على الانضمام إلى الاختبار.',
    'نزّل التطبيق من Google Play.',
  ];
  const help = `إذا ظهر أن التطبيق غير متاح لك، فتأكد من الحساب أو راسلنا على ${SUPPORT}.`;

  const text = [
    hello,
    added,
    steps.map((step, i) => `${i + 1}. ${step}`).join('\n'),
    link,
    help,
  ].join('\n\n');

  const html = `<!doctype html>
<html lang="ar" dir="rtl">
<body style="margin:0;padding:24px 12px;background:#f4f1ea;font-family:Tahoma,Arial,sans-serif;color:#1f2a24;">
  <div dir="rtl" style="max-width:520px;margin:0 auto;background:#ffffff;border-radius:16px;padding:28px 24px;text-align:right;line-height:1.9;font-size:16px;">
    <h1 style="margin:0 0 16px;font-size:22px;color:#14513b;">ونس المسلم</h1>
    <p style="margin:0 0 8px;">${escapeHtml(hello)}</p>
    <p style="margin:0 0 16px;">${escapeHtml(added)}</p>
    <ol style="margin:0 0 24px;padding:0 20px 0 0;">
      ${steps.map((step) => `<li>${escapeHtml(step)}</li>`).join('\n      ')}
    </ol>
    <p style="margin:0 0 24px;text-align:center;">
      <a href="${escapeHtml(link)}" style="display:inline-block;background:#14513b;color:#ffffff;text-decoration:none;border-radius:10px;padding:12px 28px;">انضم إلى الاختبار</a>
    </p>
    <p style="margin:0;font-size:14px;color:#5b665f;">${escapeHtml(help)}</p>
  </div>
</body>
</html>`;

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
  const message = inviteMessage({ to, name, link: env.INVITE_LINK });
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
    console.log(inviteMessage({ to, name, link: process.env.INVITE_LINK }).text);
  } else {
    const info = await sendInvite({ to, name });
    console.log(`Sent to ${to}: ${info.response}`);
  }
}
