# wanas-elmuslim.com

The website of Wanas AlMuslim: static HTML built by Node with no dependencies,
for Cloudflare Workers with static assets. One small script of its own
(`assets/stage.js`, the home page's animation), no external requests. Without it
the chapters follow one another.

## Commands

Run them from `site/`. Node 22 or newer.

| Task | Command |
| --- | --- |
| Build | `node build.mjs` |
| Release build (fails on an empty name or email) | `node build.mjs --release` |
| Check the built site | `node check.mjs` |
| Preview at http://127.0.0.1:8788 | `node preview.mjs` |
| Remake images and icons (Chrome and Pillow) | `python3 tools/make_images.py` |

## Files

| Path | What it holds |
| --- | --- |
| `content/ar`, `content/en`, `content/app` | All page text, in Markdown |
| `config.json` | Developer name (Arabic and English), email, Play URL, certificate SHA-256, Apple Team ID |
| `build.mjs`, `templates.mjs`, `lib/markdown.mjs` | Markdown to HTML, sitemap, robots, llms, headers |
| `worker.js` | App link routes. Mirrors `lib/app/web_link.dart` |
| `check.mjs` | The gate: links, meta, sitemap, Markdown twins, JSON-LD, external resources, app routes |
| `wrangler.json` | The Worker: its code, `dist/`, and the paths that reach the code first |
| `preview.mjs` | Local server with the Workers routing rules and the real worker |
| `dist/` | Output, not committed |

## Content rules

- Each page's HTML and its `.md` twin come from the same string.
- The Markdown subset is small. The build stops on anything else.
- `{{DEVELOPER_NAME}}`, `{{CONTACT_EMAIL}}` and `{{PLAY_STATUS}}` are replaced
  before both outputs are written.
- No Quran, dhikr or hadith text is typed into a page. The screenshots are the
  app's own rendering of its data, made by `tools/make_images.py`.
- The home page is one day: the front matter's `skies` gives the first chapters
  their sky, from `dawn` to `night`.
- Change a feature in the app, then change the pages that name it.
- Change `updated` in the front matter when a page changes. It is the sitemap date.

## App links

`/quran`, `/adhkar`, `/prayer`, `/tasbih`, `/tasks` and `/calendar` are pages in
the sitemap. A surah, ayah, mushaf page or adhkar section answers 200 with one
of four `noindex` templates. Any other path is 404. The worker never puts
anything from the address into a page.

`check.mjs` reads `web_link.dart`. A new app route or a changed bound fails it.

`/join` (testers) and `/feedback` are not in this site: the worker forwards them
to `api.wanas-elmuslim.com`, the developer's server (the `wanas-join` project),
and Cloudflare keeps the visitor's address in `CF-Connecting-IP`. `APP_ORIGIN`
overrides the server for a local preview.

One gap: an address that percent-encodes letters of the first word
(`/%71uran/2`) is accepted by the app and is 404 on the web.

## Cloudflare Workers

Create the Worker from the repository (Workers Builds).

| Setting | Value |
| --- | --- |
| Worker name | `wanas-elmuslim`, as in `wrangler.json` |
| Root directory | `site` |
| Build command | `node build.mjs --release && node check.mjs` |
| Deploy command | `npx wrangler deploy` |
| Custom domains (Domains & Routes) | `wanas-elmuslim.com` and `www.wanas-elmuslim.com` |

Without `wrangler.json`, `wrangler deploy` guesses a framework: it took
`config.json` and `content/` for Hugo and failed.

A new app route goes in `worker.js` and in `run_worker_first`; `check.mjs` fails
when one is missing. Worker logs are off in `wrangler.json`.

Set these on the zone before the first visit:

- Turn off Email Address Obfuscation, Rocket Loader and automatic Web Analytics.
  Each one adds a script, and the privacy page says there is none.
- Turn off "Block AI bots" (AI Crawl Control) and the managed `robots.txt`.
  Both stop the answer engines the site is written for.
- Keep `www` serving `/.well-known/` with no redirect, or Android will not
  verify links on that host. A redirect rule from `www` to the apex is fine for
  every other path.

After the first deploy, check one deep link and one missing path with
`curl -sI`, then submit `sitemap.xml` in Google Search Console and Bing
Webmaster Tools.

The preview server copies Cloudflare's documented rules. It is not Cloudflare.

## How the design was decided

Two rounds on 2026-12-26 between agy (Gemini neon, high) and OpenCode
(`mimo-v2.6-flash-free`). Codex was switched off for delegation, so OpenCode
took its place. agy wrote the code, which was then reviewed and fixed. OpenCode's
write run stopped producing output after 13 seconds and was cancelled after 13
minutes.

| Question | Positions | Decision |
| --- | --- | --- |
| Generator | Both: Python with Markdown and Jinja2 | Node, no packages. Cloudflare installs nothing and the preview runs the real worker |
| App link routes | agy: a Pages Function. OpenCode: 856 `_redirects` rules and a worker | One `_worker.js`. `_redirects` does not apply to paths a worker serves |
| Fonts | Both: ship IBM Plex, about 480 KB | System fonts, 0 bytes |
| `.md` duplicates | agy: `X-Robots-Tag: noindex` | `Link: rel="canonical"`, so answer engines may still read them |
| `noindex` pages | agy: no canonical. OpenCode: canonical to itself | No canonical. `noindex` with a canonical elsewhere can drop the target |
| `www` | Both attacked "no redirect" | Same files on both hosts, apex canonical, optional redirect rule above |

## Review notes for the owner

- The Arabic privacy policy and terms here are Modern Standard Arabic. The store
  papers are Egyptian Arabic. Read both and confirm they say the same.
- The privacy page adds a "This website" section that the store papers do not have.
- The home page and the credits page say the project owner reviewed the texts,
  as the repository README does.
