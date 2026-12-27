// Keeps the sheikh's books in R2 and hands them to the app, and is the sheikh's site.
//   GET /b/<id>.pdf    a book that came with the app;  /s/<file>.pdf|.jpg  a book the sheikh added, and its cover
//   GET /c/<id>.jpg    the covers;  /t/<id>.json.gz  the words of a book's pages, for quoting
//   GET /status        which books are in the store
//   /api/…             the accounts, the invitations, «اسأل الشيخ», the durar, the likes, the editions (src/hub.js)
//   /up/<leave>/…      bringing a book in parts, for whom the service gave a leave
//   /  /books  /durar  /k/<book>  /d/<durra>  /j/<code>  /privacy  /delete   the pages of the site
//   PUT /b/<id>.pdf    accepts only the exact file listed in books.json (size and SHA-256), so no key is needed
import books from './books.json';
import { CORS } from './hub.js';
import { invitePage, privacyPage, homePage, deletePage, bookPage, durraPage, booksPage, durarPage, articlesPage, articlePage, lostPage, linksApple, linksGoogle } from './pages.js';

export { Hub } from './hub.js';

const text = (s, status = 200) => new Response(s, { status, headers: { 'content-type': 'text/plain; charset=utf-8', ...CORS } });
const hub = (env) => env.HUB.get(env.HUB.idFromName('main'));

/** Hands out one file of the store, whole or a part of it. */
async function file(req, env, key, type, age) {
  const head = await env.BOOKS.head(key);
  if (!head) return text('not found', 404);
  const h = new Headers({ 'content-type': type, 'accept-ranges': 'bytes', etag: head.httpEtag, 'cache-control': `public, max-age=${age}`, 'access-control-allow-origin': '*' });
  const r = /^bytes=(\d+)-(\d*)$/.exec(req.headers.get('range') ?? '');
  if (r) {
    const from = Number(r[1]);
    const to = Math.min(r[2] ? Number(r[2]) : head.size - 1, head.size - 1);
    if (from > to) return new Response(null, { status: 416, headers: { 'content-range': `bytes */${head.size}` } });
    h.set('content-range', `bytes ${from}-${to}/${head.size}`);
    h.set('content-length', String(to - from + 1));
    if (req.method === 'HEAD') return new Response(null, { status: 206, headers: h });
    const o = await env.BOOKS.get(key, { range: { offset: from, length: to - from + 1 } });
    return o ? new Response(o.body, { status: 206, headers: h }) : text('not found', 404);
  }
  h.set('content-length', String(head.size));
  if (req.method === 'HEAD') return new Response(null, { headers: h });
  const o = await env.BOOKS.get(key);
  return o ? new Response(o.body, { headers: h }) : text('not found', 404);
}

/** Bringing a book in parts of 8 MB, so a weak network loses a part and not the whole book. */
async function bring(req, env, path) {
  const say = (o, status = 200) => Response.json(o, { status, headers: CORS });
  const m = /^\/up\/([0-9a-f]{20})\/(start|part|done|cover)$/.exec(path);
  if (!m) return say({ error: 'غير موجود.' }, 404);
  const leave = await hub(env).fetch(new Request('https://hub/api/shelf/leave?id=' + m[1], { headers: { 'x-key': req.headers.get('x-key') || '' } }));
  if (!leave.ok) return say(await leave.json(), leave.status);
  const u = new URL(req.url).searchParams, key = `s/${m[1]}.pdf`;
  try {
    if (m[2] === 'start' && req.method === 'POST') {
      const up = await env.BOOKS.createMultipartUpload(key, { httpMetadata: { contentType: 'application/pdf' } });
      return say({ up: up.uploadId });
    }
    if (m[2] === 'part' && req.method === 'PUT') {
      const n = parseInt(u.get('n')) || 0;
      if (n < 1 || n > 60) return say({ error: 'الملف أكبر مما يُقبل (480 م.ب).' }, 413);
      const body = await req.arrayBuffer();
      if (body.byteLength > 9 * 1048576) return say({ error: 'الجزء أكبر مما يُقبل.' }, 413);
      if (n === 1 && new TextDecoder().decode(body.slice(0, 4)) !== '%PDF') return say({ error: 'هذا الملف ليس كتابًا بصيغة PDF.' }, 400);
      const part = await env.BOOKS.resumeMultipartUpload(key, u.get('up') || '').uploadPart(n, body);
      return say({ etag: part.etag });
    }
    if (m[2] === 'done' && req.method === 'POST') {
      const d = await req.json();
      const o = await env.BOOKS.resumeMultipartUpload(key, u.get('up') || '').complete(d.parts.map((x) => ({ partNumber: x.n, etag: x.etag })));
      return say({ size: o.size });
    }
    if (m[2] === 'cover' && req.method === 'PUT') {
      const body = await req.arrayBuffer(), b = new Uint8Array(body);
      if (body.byteLength > 4 * 1048576) return say({ error: 'صورة الغلاف كبيرة.' }, 413);
      const jpg = b[0] === 0xff && b[1] === 0xd8, png = b[0] === 0x89 && b[1] === 0x50;
      if (!jpg && !png) return say({ error: 'صورة الغلاف غير صالحة.' }, 400);
      await env.BOOKS.put(`s/${m[1]}.jpg`, body, { httpMetadata: { contentType: png ? 'image/png' : 'image/jpeg' } });
      return say({ ok: true });
    }
  } catch {
    return say({ error: 'تعذّر رفع هذا الجزء. حاول مرة أخرى.' }, 502);
  }
  return say({ error: 'غير موجود.' }, 404);
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const { pathname } = url;
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    if (url.hostname.startsWith('www.')) return Response.redirect(`https://${url.hostname.slice(4)}${pathname}${url.search}`, 301);
    if (pathname.startsWith('/api/')) return hub(env).fetch(req);
    if (pathname.startsWith('/up/')) return bring(req, env, pathname);
    const get = req.method === 'GET' || req.method === 'HEAD';
    if (get) {
      if (pathname === '/ping') return Response.json({ app: 'alhashidi' }, { headers: { ...CORS, 'cache-control': 'no-store' } });
      if (pathname === '/.well-known/apple-app-site-association' || pathname === '/apple-app-site-association') return linksApple();
      if (pathname === '/.well-known/assetlinks.json') return linksGoogle();
      if (pathname === '/') return homePage(req, env);
      if (pathname === '/books') return booksPage(req, env);
      if (pathname === '/durar') return durarPage(req, env);
      if (pathname === '/articles') return articlesPage(req, env);
      if (/^\/a\/\d+$/.test(pathname)) return articlePage(req, env, pathname.slice(3));
      if (pathname === '/privacy') return privacyPage();
      if (pathname === '/delete') return deletePage();
      if (pathname.startsWith('/j/')) return invitePage(pathname.slice(3), env, req);
      if (pathname.startsWith('/k/')) return bookPage(req, env, pathname.slice(3));
      if (pathname.startsWith('/d/')) return durraPage(req, env, pathname.slice(3));
      if (/^\/(c|t|i)\/[\w.-]+$/.test(pathname)) {
        const r = await env.ASSETS.fetch(new Request(new URL(pathname, url), { headers: req.headers }));
        const h = new Headers(r.headers);
        h.set('access-control-allow-origin', '*');
        if (r.ok) h.set('cache-control', 'public, max-age=604800');
        return new Response(r.body, { status: r.status, headers: h });
      }
      const s = /^\/(s\/[0-9a-f]{20})\.(pdf|jpg)$/.exec(pathname);
      if (s) return file(req, env, pathname.slice(1), s[2] === 'pdf' ? 'application/pdf' : 'image/jpeg', 604800);
    }
    if (pathname === '/status' && req.method === 'GET') {
      const have = {};
      let cursor;
      do {
        const l = await env.BOOKS.list({ cursor });
        for (const o of l.objects) have[o.key] = o.size;
        cursor = l.truncated ? l.cursor : undefined;
      } while (cursor);
      const ids = Object.keys(books);
      const missing = ids.filter((i) => have[`${i}.pdf`] !== books[i][0]);
      return Response.json({ books: ids.length, stored: ids.length - missing.length, missing });
    }
    const id = /^\/b\/(b\d{2,3})\.pdf$/.exec(pathname)?.[1];
    if (!id || !Object.hasOwn(books, id)) return get ? lostPage() : text('not found', 404);
    const key = `${id}.pdf`;
    const [size, sha256] = books[id];

    if (req.method === 'PUT') {
      if (Number(req.headers.get('content-length')) !== size) return text('not the listed file', 403);
      const old = await env.BOOKS.head(key);
      if (old?.customMetadata?.sha256 === sha256) return text('already stored');
      try {
        await env.BOOKS.put(key, req.body, { sha256, customMetadata: { sha256 }, httpMetadata: { contentType: 'application/pdf' } });
      } catch {
        return text('not the listed file', 403);
      }
      return text('stored', 201);
    }
    if (!get) return text('method not allowed', 405);
    return file(req, env, key, 'application/pdf', 86400);
  },
};
