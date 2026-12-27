// App-link routes for wanas-elmuslim.com. Mirrors lib/app/web_link.dart:
// only the shapes the app reads are handled, everything else falls through
// to the static assets. Host and scheme are not checked, so previews work.
// The build replaces the SECURITY_HEADERS object with the real headers.

const SECURITY_HEADERS = {}; // @inject-security-headers

const SURAH_COUNT = 114;
const LONGEST_SURAH = 286;
const MUSHAF_PAGES = 604;
const MAX_LINK_LENGTH = 512;

// The signup and feedback pages live on the developer's server, under this
// domain's own addresses.
const SERVER_PAGES = ['join', 'feedback'];
const APP_ORIGIN = 'https://api.wanas-elmuslim.com';

const ROUTES = ['quran', 'adhkar', 'prayer', 'tasbih', 'tasks', 'calendar', 'open'];
const SEGMENT = /^[a-z0-9-]{1,32}$/;
const NUMBER = /^[1-9][0-9]{0,2}$/;

function within(text, max) {
  return NUMBER.test(text) && Number(text) <= max;
}

// Asset headers, minus Link, plus the security headers; noindex for the
// deep templates and for *.workers.dev hosts.
async function assetResponse(env, request, path, status, noindex) {
  const asset = await env.ASSETS.fetch(new URL(path, request.url));
  const headers = new Headers(asset.headers);
  headers.delete('link');
  for (const name of Object.keys(SECURITY_HEADERS)) {
    headers.set(name, SECURITY_HEADERS[name]);
  }
  if (noindex || new URL(request.url).hostname.endsWith('.workers.dev')) {
    headers.set('X-Robots-Tag', 'noindex');
  }
  return new Response(asset.body, { status: status ?? asset.status, headers });
}

function plain(status, text, extra = {}) {
  return new Response(text, {
    status,
    headers: {
      ...SECURITY_HEADERS,
      'Content-Type': 'text/plain; charset=utf-8',
      'Cache-Control': 'no-store',
      ...extra,
    },
  });
}

const unavailable = () => plain(503, 'الصفحة غير متاحة الآن. راسلنا على support@wanas-elmuslim.com');

// Only what the server reads goes on. The visitor's address needs no header of
// ours: Cloudflare keeps it on a request within the zone.
const PASSED = ['content-type', 'content-encoding', 'origin', 'sec-fetch-site'];
const MAX_FORM = 32 * 1024;

async function forward(request, env) {
  const url = new URL(request.url);
  // The server takes the forms from the bare domain only.
  if (url.hostname.startsWith('www.')) {
    url.hostname = url.hostname.slice(4);
    return Response.redirect(url.href, 308);
  }
  if (!['GET', 'HEAD', 'POST'].includes(request.method)) {
    return plain(405, 'Method Not Allowed', { Allow: 'GET, HEAD, POST' });
  }
  const headers = new Headers();
  for (const name of PASSED) {
    const value = request.headers.get(name);
    if (value !== null) headers.set(name, value);
  }
  let body;
  if (request.method === 'POST') {
    // Browsers always declare a form's size; refuse before reading it.
    const declared = request.headers.get('content-length');
    if (declared === null || Number(declared) > MAX_FORM) return plain(413, 'Payload Too Large');
    body = await request.arrayBuffer();
    if (body.byteLength > MAX_FORM) return plain(413, 'Payload Too Large');
  }
  try {
    const target = new URL(url.pathname, env.APP_ORIGIN || APP_ORIGIN);
    // The server reads where a visitor came from, as in /join?src=telegram.
    target.search = url.search;
    // The server's own redirects go back to the browser as they are.
    const response = await fetch(target, { method: request.method, headers, body, redirect: 'manual' });
    return response.status > 500 ? unavailable() : response;
  } catch {
    return unavailable();
  }
}

function notFound(env, request) {
  return assetResponse(env, request, '/404', 404, true);
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    // Everything whose first segment is not one of our app routes is static.
    let first = '';
    try {
      first = decodeURIComponent(url.pathname.split('/')[1] || '');
    } catch {
      first = '';
    }
    if (SERVER_PAGES.includes(first)) return forward(request, env);
    if (!ROUTES.includes(first)) return env.ASSETS.fetch(request);

    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response('Method Not Allowed', {
        status: 405,
        headers: { ...SECURITY_HEADERS, Allow: 'GET, HEAD' },
      });
    }

    // The open/* templates are never served as routes.
    if (first === 'open') return notFound(env, request);
    if (url.href.length > MAX_LINK_LENGTH) return notFound(env, request);

    // Split the raw pathname, then percent-decode each part.
    const parts = [];
    for (const piece of url.pathname.slice(1).split('/')) {
      try {
        parts.push(decodeURIComponent(piece));
      } catch {
        return notFound(env, request);
      }
    }
    if (parts[parts.length - 1] === '') parts.pop();
    if (parts.length > 3 || !parts.every((part) => SEGMENT.test(part))) {
      return notFound(env, request);
    }

    let asset = null;
    let deep = false;
    if (parts.length === 1 && parts[0] === 'quran') asset = '/quran';
    else if (parts.length === 1 && parts[0] === 'adhkar') asset = '/adhkar';
    else if (parts.length === 1 && parts[0] === 'prayer') asset = '/prayer';
    else if (parts.length === 1 && parts[0] === 'tasbih') asset = '/tasbih';
    else if (parts.length === 1 && parts[0] === 'tasks') asset = '/tasks';
    else if (parts.length === 1 && parts[0] === 'calendar') asset = '/calendar';
    else if (parts[0] === 'quran' && parts[1] === 'page' && parts.length === 3 && within(parts[2], MUSHAF_PAGES)) {
      asset = '/open/page';
      deep = true;
    } else if (parts[0] === 'quran' && parts.length === 2 && within(parts[1], SURAH_COUNT)) {
      asset = '/open/surah';
      deep = true;
    } else if (parts[0] === 'quran' && parts.length === 3 && within(parts[1], SURAH_COUNT) && within(parts[2], LONGEST_SURAH)) {
      asset = '/open/ayah';
      deep = true;
    } else if (parts[0] === 'adhkar' && parts.length === 2) {
      asset = '/open/section';
      deep = true;
    }

    if (asset === null) return notFound(env, request);
    return assetResponse(env, request, asset, null, deep);
  },
};
