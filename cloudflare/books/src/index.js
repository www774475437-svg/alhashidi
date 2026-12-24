// Keeps the sheikh's books in R2 and hands them to the app.
//   GET /b/<id>.pdf   the book (whole or a part of it)
//   GET /status       which books are in the store
//   /api/…           the accounts, the invitations and «اسأل الشيخ» (src/hub.js)
//   /j/<code>        the page of an invitation;  /privacy  the privacy page
//   PUT /b/<id>.pdf   accepts only the exact file listed in books.json (size and SHA-256), so no key is needed
import books from './books.json';
import { CORS } from './hub.js';
import { invitePage, privacyPage, homePage, deletePage } from './pages.js';

export { Hub } from './hub.js';

const text = (s, status = 200) => new Response(s, { status, headers: { 'content-type': 'text/plain; charset=utf-8' } });

export default {
  async fetch(req, env) {
    const { pathname } = new URL(req.url);
    if (pathname.startsWith('/api/')) {
      if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
      return env.HUB.get(env.HUB.idFromName('main')).fetch(req);
    }
    if (req.method === 'GET' && pathname === '/') return homePage();
    if (req.method === 'GET' && pathname === '/privacy') return privacyPage();
    if (req.method === 'GET' && pathname === '/delete') return deletePage();
    if (req.method === 'GET' && pathname.startsWith('/j/')) return invitePage(pathname.slice(3), env, req);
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
    if (!id || !Object.hasOwn(books, id)) return text('not found', 404);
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
    if (req.method !== 'GET' && req.method !== 'HEAD') return text('method not allowed', 405);

    const head = await env.BOOKS.head(key);
    if (!head) return text('not found', 404);
    const h = new Headers({
      'content-type': 'application/pdf',
      'accept-ranges': 'bytes',
      etag: head.httpEtag,
      'cache-control': 'public, max-age=86400',
      'access-control-allow-origin': '*',
    });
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
  },
};
