// The people of the app and «اسأل الشيخ»: accounts kept by a key on the phone, to which a reader may tie his
// e-mail (proved by Firebase sign-in, so the same account opens on another phone); the developer, the sheikh
// and his supervisors, invitations, and the questions with their answers.
// All of it lives in one small database inside this Durable Object.
import { DurableObject } from 'cloudflare:workers';
import { push } from './push.js';
import books from './books.json';

// the developer's own code opens his panel; only its fingerprint is written here
const DEV_HASH = 'c5433c35723fa88fce6a4e1e35a08226eb14e16b485006492e9510747e25e029';
// the developer's e-mail: whoever proves it is his own is the developer; only its fingerprint is written here
const DEV_MAIL_HASH = 'c4803431520062db14e0a60740a5ad9f6e8eace849fffe61ba7ce2536b31ddbe';
const RANK = { '': 0, mod: 1, sheikh: 2, dev: 3 };
// the sheikh's e-mail is kept as a secret of the service (SHEIKH_MAIL), never written here
const isSheikhMail = (env, e) => !!e && String(env.SHEIKH_MAIL || '').toLowerCase().split(/[\s,]+/).includes(e);
const mailOf = (s) => {
  const e = String(s ?? '').trim().toLowerCase();
  return e.length <= 120 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e) ? e : '';
};
const DAY = 86400000;
const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json; charset=utf-8', ...CORS } });
export const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'content-type, x-key', 'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS' };
const no = (why, status = 400) => json({ error: why }, status);
const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
const sha = async (s) => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)));
const rand = (n) => hex(crypto.getRandomValues(new Uint8Array(n)));
const clean = (s, max) => String(s ?? '').replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '').trim().slice(0, max);
const PERMS = ['ask', 'durar', 'books'];
const SECTIONS = ['العقيدة والمنهج', 'السيرة والحديث', 'الفقه والعبادات', 'القرآن وحفظه', 'الخطب والمواعظ', 'الآداب والأخلاق', 'الأسرة والمشاعر', 'اللغة والأدب', 'الفوائد والمنتقيات', 'متفرقات'];
const OWN = 10000000; // what is published inside the app is numbered from here, above the channel's own numbers

export class Hub extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec(`
      CREATE TABLE IF NOT EXISTS acct(id INTEGER PRIMARY KEY, kh TEXT UNIQUE NOT NULL, name TEXT NOT NULL DEFAULT '', role TEXT NOT NULL DEFAULT '',
        perms TEXT NOT NULL DEFAULT '', created INTEGER NOT NULL, seen INTEGER NOT NULL, blocked INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS invite(code TEXT PRIMARY KEY, role TEXT NOT NULL, perms TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '',
        by INTEGER NOT NULL, created INTEGER NOT NULL, used_by INTEGER, used_at INTEGER);
      CREATE TABLE IF NOT EXISTS q(id INTEGER PRIMARY KEY AUTOINCREMENT, by INTEGER NOT NULL, name TEXT NOT NULL DEFAULT '', text TEXT NOT NULL, at INTEGER NOT NULL,
        ans TEXT, ans_at INTEGER, ans_by INTEGER, seen INTEGER NOT NULL DEFAULT 0);
      CREATE INDEX IF NOT EXISTS q_by ON q(by, id);
      CREATE INDEX IF NOT EXISTS q_open ON q(ans_at, id);
      CREATE TABLE IF NOT EXISTS kv(k TEXT PRIMARY KEY, v TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS rate(k TEXT PRIMARY KEY, n INTEGER NOT NULL, day INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS keys(kh TEXT PRIMARY KEY, id INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS grants(email TEXT PRIMARY KEY, role TEXT NOT NULL, perms TEXT NOT NULL DEFAULT '', by INTEGER NOT NULL, at INTEGER NOT NULL);
    `);
    // what came after the first accounts: the e-mail, then what «اسأل الشيخ» learned later
    for (const c of ['acct ADD COLUMN email TEXT', "acct ADD COLUMN nt TEXT", "q ADD COLUMN ch TEXT NOT NULL DEFAULT ''", "q ADD COLUMN about TEXT NOT NULL DEFAULT ''",
      'q ADD COLUMN star INTEGER NOT NULL DEFAULT 0', 'q ADD COLUMN pin INTEGER NOT NULL DEFAULT 0', 'q ADD COLUMN read_at INTEGER', 'q ADD COLUMN pub INTEGER', 'q ADD COLUMN first INTEGER NOT NULL DEFAULT 0']) {
      try {
        this.sql.exec('ALTER TABLE ' + c);
      } catch {
        // it is there already
      }
    }
    this.sql.exec(`
      CREATE TABLE IF NOT EXISTS likes(id INTEGER NOT NULL, book TEXT NOT NULL, at INTEGER NOT NULL, PRIMARY KEY(id, book));
      CREATE INDEX IF NOT EXISTS likes_book ON likes(book);
      CREATE TABLE IF NOT EXISTS book(id TEXT PRIMARY KEY, t TEXT NOT NULL, s TEXT NOT NULL DEFAULT '', c TEXT NOT NULL, own INTEGER NOT NULL DEFAULT 1,
        shown INTEGER NOT NULL DEFAULT 1, by INTEGER NOT NULL, at INTEGER NOT NULL, upd INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS ed(id INTEGER PRIMARY KEY AUTOINCREMENT, book TEXT NOT NULL, label TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '', file TEXT NOT NULL,
        cover TEXT NOT NULL DEFAULT '', n INTEGER NOT NULL DEFAULT 0, z INTEGER NOT NULL DEFAULT 0, cur INTEGER NOT NULL DEFAULT 0, shown INTEGER NOT NULL DEFAULT 0, by INTEGER NOT NULL, at INTEGER NOT NULL);
      CREATE INDEX IF NOT EXISTS ed_book ON ed(book);
      CREATE TABLE IF NOT EXISTS durra(id INTEGER PRIMARY KEY, h TEXT NOT NULL DEFAULT '', t TEXT NOT NULL, book TEXT NOT NULL DEFAULT '', page INTEGER NOT NULL DEFAULT 0,
        hidden INTEGER NOT NULL DEFAULT 0, by INTEGER NOT NULL, at INTEGER NOT NULL, upd INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS fatwa(id INTEGER PRIMARY KEY AUTOINCREMENT, q TEXT NOT NULL, a TEXT NOT NULL, ch TEXT NOT NULL DEFAULT '', at INTEGER NOT NULL, by INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS news(id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL, title TEXT NOT NULL, text TEXT NOT NULL DEFAULT '', ref TEXT NOT NULL DEFAULT '', at INTEGER NOT NULL);
      CREATE TABLE IF NOT EXISTS up(id TEXT PRIMARY KEY, by INTEGER NOT NULL, at INTEGER NOT NULL);
    `);
    this.sql.exec('CREATE UNIQUE INDEX IF NOT EXISTS acct_email ON acct(email) WHERE email IS NOT NULL');
  }

  one(q, ...a) {
    const r = this.sql.exec(q, ...a).toArray();
    return r.length ? r[0] : null;
  }
  all(q, ...a) {
    return this.sql.exec(q, ...a).toArray();
  }
  get(k, d) {
    const r = this.one('SELECT v FROM kv WHERE k=?', k);
    return r ? JSON.parse(r.v) : d;
  }
  set(k, v) {
    this.sql.exec('INSERT INTO kv(k,v) VALUES(?,?) ON CONFLICT(k) DO UPDATE SET v=excluded.v', k, JSON.stringify(v));
  }
  /** Counts one more of something today; false when the day's share is spent. */
  allow(k, max) {
    const day = Math.floor(Date.now() / DAY);
    const r = this.one('SELECT n, day FROM rate WHERE k=?', k);
    const n = r && r.day === day ? r.n : 0;
    if (n >= max) return false;
    this.sql.exec('INSERT INTO rate(k,n,day) VALUES(?,?,?) ON CONFLICT(k) DO UPDATE SET n=excluded.n, day=excluded.day', k, n + 1, day);
    return true;
  }
  config() {
    return { ask: !!this.get('ask', false), tone: this.get('tone', null), limit: this.get('limit', 5), word: this.get('word', ''), site: this.get('site', 'https://faisalalhashidi.com'), lib: this.get('lib', 0) };
  }
  /** Something the readers see has changed: the phones read the lists again. */
  bump() {
    const v = Math.max(this.get('lib', 0) + 1, Date.now());
    this.set('lib', v);
    return v;
  }
  can(a, what) {
    return a.role === 'sheikh' || a.role === 'dev' || (a.role === 'mod' && a.perms.split(',').includes(what));
  }
  /** The names an account's notices go under: long and random, so no one guesses another's. */
  topics(a) {
    let nt = a.nt;
    if (!nt) {
      nt = rand(12);
      this.sql.exec('UPDATE acct SET nt=? WHERE id=?', nt, a.id);
    }
    let staff = this.get('staff_topic', '');
    if (!staff) this.set('staff_topic', (staff = 's_' + rand(12)));
    return ['u_' + nt, ...(this.canAnswer(a) ? [staff] : [])];
  }
  /** Written in «الجديد», and sent to the phones. It never keeps the one who published waiting, nor fails him. */
  tell(kind, title, text, ref) {
    this.sql.exec('INSERT INTO news(kind,title,text,ref,at) VALUES(?,?,?,?,?)', kind, title, text, ref, Date.now());
    this.sql.exec('DELETE FROM news WHERE id NOT IN (SELECT id FROM news ORDER BY id DESC LIMIT 200)');
    this.send(kind === 'durra' ? 'durar' : 'books', title, text, ref);
  }
  send(topic, title, text, ref) {
    this.ctx.waitUntil(push(this.env, topic, title, text, ref).catch((e) => console.log('push', String(e).slice(0, 200))));
  }
  edOf(e) {
    return { id: e.id, label: e.label, note: e.note, file: e.file, cover: e.cover, n: e.n, z: e.z, at: e.at, cur: !!e.cur, shown: !!e.shown };
  }
  /** All that was added or changed inside the app, laid by the phone over what it came with. */
  library(all) {
    const eds = {};
    for (const e of this.all('SELECT * FROM ed ORDER BY id')) if (all || e.cur || e.shown) (eds[e.book] ??= []).push(this.edOf(e));
    return {
      v: this.get('lib', 0),
      books: this.all(`SELECT * FROM book ${all ? '' : 'WHERE shown=1'} ORDER BY at DESC`).map((b) => ({ id: b.id, t: b.t, s: b.s, c: b.c, own: !!b.own, shown: !!b.shown, at: b.at, upd: b.upd })),
      off: this.all('SELECT id FROM book WHERE shown=0').map((b) => b.id),
      eds,
      durar: this.all('SELECT id,h,t,book,page,at FROM durra WHERE hidden=0 ORDER BY at DESC LIMIT 2000'),
      hidden: this.all('SELECT id FROM durra WHERE hidden=1').map((d) => d.id),
      fatwas: this.all('SELECT id,q,a,ch,at FROM fatwa ORDER BY id DESC LIMIT 1000'),
      news: this.all('SELECT id,kind,title,text,ref,at FROM news ORDER BY id DESC LIMIT 60'),
    };
  }
  likes() {
    const o = {};
    for (const r of this.all('SELECT book, COUNT(*) n FROM likes GROUP BY book')) o[r.book] = r.n;
    return o;
  }
  known(id) {
    return Object.hasOwn(books, id) || !!this.one('SELECT 1 x FROM book WHERE id=?', id);
  }
  nameOf(id) {
    const b = this.one('SELECT t FROM book WHERE id=?', id);
    return b ? b.t : '';
  }
  /// The sheikh is the sheikh on every phone he signs in on: his e-mail was proved his before it was kept.
  knowSheikh(a) {
    if (a.role === 'sheikh' || a.role === 'dev' || !isSheikhMail(this.env, a.email)) return a;
    this.sql.exec("UPDATE acct SET role='sheikh', perms='', blocked=0 WHERE id=?", a.id);
    return { ...a, role: 'sheikh', perms: '', blocked: 0 };
  }
  face(a) {
    return { id: a.id, name: a.name, role: a.role, perms: a.perms ? a.perms.split(',') : [], blocked: !!a.blocked, email: a.email || null };
  }
  canAnswer(a) {
    return a.role === 'sheikh' || (a.role === 'mod' && a.perms.split(',').includes('ask'));
  }
  counts(a) {
    const out = { answers: this.one('SELECT COUNT(*) n FROM q WHERE by=? AND ans_at IS NOT NULL AND seen=0', a.id).n };
    if (this.canAnswer(a)) out.inbox = this.one('SELECT COUNT(*) n FROM q WHERE ans_at IS NULL').n;
    return out;
  }

  async fetch(req) {
    try {
      return await this.route(req);
    } catch (e) {
      return no('تعذّر تنفيذ الطلب.', 500);
    }
  }

  async route(req) {
    const url = new URL(req.url);
    const p = url.pathname.replace(/^\/api/, '');
    const m = req.method;
    const now = Date.now();
    const ip = req.headers.get('cf-connecting-ip') || 'local';
    let body = {};
    if (m === 'POST' || m === 'PUT') {
      const t = await req.text();
      if (t.length > 40000) return no('الرسالة أطول مما يُقبل.', 413);
      try {
        body = t ? JSON.parse(t) : {};
      } catch {
        return no('طلب غير مفهوم.');
      }
    }

    if (p === '/config' && m === 'GET') return json({ config: this.config(), likes: this.likes() });
    // the additions: nothing is sent again to a phone that has the latest
    if (p === '/lib' && m === 'GET') {
      const v = this.get('lib', 0);
      if (url.searchParams.get('v') === String(v)) return json({ v, same: true, likes: this.likes() });
      return json({ ...this.library(false), likes: this.likes() });
    }
    if (p === '/invite' && m === 'GET') {
      const c = clean(url.searchParams.get('code'), 80);
      if ((await sha(c)) === DEV_HASH) return json({ role: 'dev', used: false });
      const i = this.one('SELECT role, used_by FROM invite WHERE code=?', c);
      return i ? json({ role: i.role, used: i.used_by != null }) : no('الدعوة غير موجودة.', 404);
    }
    if (p === '/hello' && m === 'POST') {
      if (!this.allow('hello:' + ip, 300)) return no('محاولات كثيرة من هذا الجهاز اليوم. حاول غدًا.', 429);
      const key = rand(32);
      let id;
      do {
        id = 1000000 + (crypto.getRandomValues(new Uint32Array(1))[0] % 9000000);
      } while (this.one('SELECT 1 x FROM acct WHERE id=?', id));
      this.sql.exec('INSERT INTO acct(id,kh,name,created,seen) VALUES(?,?,?,?,?)', id, await sha(key), clean(body.name, 40), now, now);
      const a = this.one('SELECT * FROM acct WHERE id=?', id);
      return json({ key, me: this.face(a), config: this.config(), counts: this.counts(a) });
    }

    // everything below is for an account
    const key = req.headers.get('x-key') || '';
    const kh = key.length === 64 ? await sha(key) : '';
    // a phone opens the account it made, or the account its owner signed in to with his e-mail
    let me = kh ? this.one('SELECT * FROM acct WHERE kh=?', kh) || this.one('SELECT a.* FROM keys k JOIN acct a ON a.id=k.id WHERE k.kh=?', kh) : null;
    if (!me) return no('الحساب غير معروف.', 401);
    const dev = me.role === 'dev', sheikh = me.role === 'sheikh', boss = dev || sheikh;

    // the e-mail: the phone sends the token Firebase gave it, and Google says whose it is
    if (p === '/mail' && m === 'POST') {
      if (!this.allow('mail:' + me.id, 40)) return no('محاولات كثيرة اليوم. حاول غدًا.', 429);
      const fbKey = this.env.FB_KEY || '';
      if (!fbKey) return no('الدخول بالبريد لم يُفعَّل في الخدمة بعد.', 503);
      let u = null;
      try {
        const r = await fetch(`${this.env.IDT || 'https://identitytoolkit.googleapis.com'}/v1/accounts:lookup?key=${fbKey}`, {
          method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ idToken: String(body.idToken || '').slice(0, 4000) }) });
        const d = await r.json();
        if (r.ok && d.users && d.users.length) u = d.users[0];
      } catch {
        return no('تعذّر التحقق من البريد الآن. حاول بعد قليل.', 502);
      }
      const email = mailOf(u && u.email);
      if (!email) return no('انتهت جلسة الدخول. سجّل الدخول من جديد.', 400);
      if (!u.emailVerified) return json({ verified: false, email });
      if (me.email && me.email !== email) return no('هذا الجوال داخل ببريد آخر. سجّل الخروج أولًا.', 409);
      let t = me;
      const other = this.one('SELECT * FROM acct WHERE email=?', email);
      if (other && other.id !== me.id) {
        // the owner of this e-mail has an account already: this phone joins it, and brings what it had
        this.sql.exec('UPDATE q SET by=? WHERE by=?', other.id, me.id);
        this.sql.exec('UPDATE OR IGNORE likes SET id=? WHERE id=?', other.id, me.id);
        this.sql.exec('DELETE FROM likes WHERE id=?', me.id);
        this.sql.exec('UPDATE invite SET by=? WHERE by=?', other.id, me.id);
        this.sql.exec('UPDATE invite SET used_by=? WHERE used_by=?', other.id, me.id);
        if (RANK[me.role] > RANK[other.role]) this.sql.exec('UPDATE acct SET role=?, perms=? WHERE id=?', me.role, me.perms, other.id);
        if (!other.name && me.name) this.sql.exec('UPDATE acct SET name=? WHERE id=?', me.name, other.id);
        this.sql.exec('DELETE FROM keys WHERE id=?', me.id);
        this.sql.exec('DELETE FROM acct WHERE id=?', me.id);
        this.sql.exec('INSERT INTO keys(kh,id) VALUES(?,?) ON CONFLICT(kh) DO UPDATE SET id=excluded.id', kh, other.id);
        t = this.one('SELECT * FROM acct WHERE id=?', other.id);
      } else if (!me.email) {
        this.sql.exec('UPDATE acct SET email=? WHERE id=?', email, me.id);
        t = { ...me, email };
      }
      if ((await sha(email)) === DEV_MAIL_HASH) {
        if (t.role !== 'dev') this.sql.exec("UPDATE acct SET role='dev', perms='' WHERE id=?", t.id);
        t = { ...t, role: 'dev', perms: '' };
      } else {
        const g = this.one('SELECT * FROM grants WHERE email=?', email);
        if (g) {
          if (RANK[g.role] > RANK[t.role]) {
            this.sql.exec('UPDATE acct SET role=?, perms=?, blocked=0 WHERE id=?', g.role, g.perms, t.id);
            t = { ...t, role: g.role, perms: g.perms, blocked: 0 };
          }
          this.sql.exec('DELETE FROM grants WHERE email=?', email);
        }
        t = this.knowSheikh(t);
      }
      return json({ verified: true, me: this.face(t), config: this.config(), counts: this.counts(t) });
    }
    if (p === '/mail/out' && m === 'POST') {
      // this phone leaves the account; the account stays, and opens again by signing in
      if (me.kh === kh) {
        if (me.email) this.sql.exec('UPDATE acct SET kh=? WHERE id=?', 'left:' + rand(16), me.id);
      } else this.sql.exec('DELETE FROM keys WHERE kh=?', kh);
      return json({ ok: true, left: !!me.email });
    }

    if (p === '/me' && m === 'GET') {
      this.sql.exec('UPDATE acct SET seen=? WHERE id=?', now, me.id);
      me = this.knowSheikh(me);
      return json({ me: this.face(me), config: this.config(), counts: this.counts(me), topics: this.topics(me), likes: this.likes(), mine: this.all('SELECT book FROM likes WHERE id=?', me.id).map((x) => x.book) });
    }
    // one like for each account on each book; pressing again takes it back
    if (p === '/like' && m === 'POST') {
      const b = clean(body.book, 20);
      if (!this.known(b)) return no('الكتاب غير موجود.', 404);
      if (!this.allow('like:' + me.id, 400)) return no('ضغطات كثيرة اليوم. حاول غدًا.', 429);
      if (body.on) this.sql.exec('INSERT OR IGNORE INTO likes(id,book,at) VALUES(?,?,?)', me.id, b, now);
      else this.sql.exec('DELETE FROM likes WHERE id=? AND book=?', me.id, b);
      return json({ ok: true, n: this.one('SELECT COUNT(*) n FROM likes WHERE book=?', b).n });
    }
    if (p === '/me' && m === 'PUT') {
      const name = clean(body.name, 40);
      this.sql.exec('UPDATE acct SET name=? WHERE id=?', name, me.id);
      this.sql.exec('UPDATE q SET name=? WHERE by=?', name, me.id);
      return json({ me: this.face({ ...me, name }) });
    }
    if (p === '/me' && m === 'DELETE') {
      this.sql.exec('DELETE FROM q WHERE by=?', me.id);
      this.sql.exec('DELETE FROM likes WHERE id=?', me.id);
      this.sql.exec('DELETE FROM invite WHERE by=? AND used_by IS NULL', me.id);
      this.sql.exec('DELETE FROM keys WHERE id=?', me.id);
      this.sql.exec('DELETE FROM acct WHERE id=?', me.id);
      return json({ ok: true });
    }
    if (p === '/join' && m === 'POST') {
      if (!this.allow('join:' + me.id, 15)) return no('محاولات كثيرة اليوم. حاول غدًا.', 429);
      const code = clean(String(body.code || '').split('/').pop(), 80);
      if ((await sha(code)) === DEV_HASH) {
        this.sql.exec("UPDATE acct SET role='dev', perms='' WHERE id=?", me.id);
        return json({ me: this.face({ ...me, role: 'dev', perms: '' }) });
      }
      const i = this.one('SELECT * FROM invite WHERE code=?', code);
      if (!i) return no('رمز الدعوة غير صحيح.', 404);
      if (i.used_by != null) return no('هذه الدعوة استُعملت من قبل. اطلب دعوة جديدة.', 410);
      if (dev) return no('حسابك حساب المطوّر، فلا يحتاج إلى دعوة.');
      this.sql.exec('UPDATE acct SET role=?, perms=? WHERE id=?', i.role, i.perms, me.id);
      this.sql.exec('UPDATE invite SET used_by=?, used_at=? WHERE code=?', me.id, now, code);
      return json({ me: this.face({ ...me, role: i.role, perms: i.perms }) });
    }

    // the questions
    if (p === '/q' && m === 'POST') {
      if (!this.config().ask) return no('«اسأل الشيخ» مغلق الآن.', 403);
      if (me.blocked) return no('لا يمكنك إرسال الأسئلة من هذا الحساب.', 403);
      const text = clean(body.text, 2000);
      if (text.length < 5) return no('اكتب سؤالك أولًا.');
      const lim = this.get('limit', 5);
      if (!this.allow('q:' + me.id, lim)) return no(`بلغت حدّ الأسئلة في اليوم الواحد (${lim}). أرسل ما بقي غدًا.`, 429);
      const name = body.name != null ? clean(body.name, 40) : me.name;
      if (name !== me.name) this.sql.exec('UPDATE acct SET name=? WHERE id=?', name, me.id);
      this.sql.exec('INSERT INTO q(by,name,text,at,ch,about) VALUES(?,?,?,?,?,?)', me.id, name, text, now, clean(body.ch, 40), clean(body.about, 120));
      const qid = this.one('SELECT last_insert_rowid() id').id;
      this.topics(me);
      this.send(this.get('staff_topic', ''), 'سؤال جديد', 'وصل سؤال جديد إلى «اسأل الشيخ»', 'ask');
      return json({ ok: true, id: qid });
    }
    if (p === '/q/mine' && m === 'GET') {
      const list = this.all('SELECT id, text, at, ans, ans_at, ch, about, read_at, pub, first FROM q WHERE by=? ORDER BY id DESC LIMIT 100', me.id);
      this.sql.exec('UPDATE q SET seen=1 WHERE by=? AND ans_at IS NOT NULL', me.id);
      return json({ list });
    }
    if (p === '/q/inbox' && m === 'GET') {
      if (!this.canAnswer(me)) return no('هذه الصفحة للشيخ ومن يأذن له.', 403);
      const open = url.searchParams.get('open') !== '0';
      const before = parseInt(url.searchParams.get('before') || '0') || 0;
      const star = url.searchParams.get('star') === '1';
      const find = clean(url.searchParams.get('find'), 60), of = parseInt(url.searchParams.get('of') || '0') || 0;
      const args = [];
      let where = star ? 'q.star=1' : `q.ans_at IS ${open ? '' : 'NOT'} NULL`;
      if (of) (where = 'q.by=?'), args.push(of);
      if (find) (where = "(q.text LIKE ? OR q.ans LIKE ? OR q.name LIKE ?)"), args.length = 0, args.push(`%${find}%`, `%${find}%`, `%${find}%`);
      if (before) (where += ' AND q.id < ?'), args.push(before);
      const list = this.all(
        `SELECT q.id, q.by, q.name, q.text, q.at, q.ans, q.ans_at, q.ch, q.about, q.star, q.pin, q.pub, q.first, COALESCE(a.blocked,0) blocked FROM q LEFT JOIN acct a ON a.id=q.by
         WHERE ${where} ORDER BY q.pin DESC, q.id ${open && !star && !find && !of ? 'ASC' : 'DESC'} LIMIT 60`, ...args);
      return json({ list, counts: this.counts(me), ready: this.get('ready', []) });
    }
    let mm = /^\/q\/(\d+)\/answer$/.exec(p);
    if (mm && m === 'POST') {
      if (!this.canAnswer(me)) return no('الجواب للشيخ ومن يأذن له.', 403);
      const text = clean(body.text, 6000);
      if (text.length < 2) return no('اكتب الجواب أولًا.');
      const q = this.one('SELECT * FROM q WHERE id=?', +mm[1]);
      if (!q) return no('السؤال غير موجود.', 404);
      let pub = q.pub;
      if ('publish' in body) {
        // published without the asker's name; taking it back removes it from everyone
        if (body.publish) {
          const qt = clean(body.q, 2000) || q.text;
          if (pub && this.one('SELECT 1 x FROM fatwa WHERE id=?', pub)) this.sql.exec('UPDATE fatwa SET q=?, a=?, ch=? WHERE id=?', qt, text, q.ch, pub);
          else {
            this.sql.exec('INSERT INTO fatwa(q,a,ch,at,by) VALUES(?,?,?,?,?)', qt, text, q.ch, now, me.id);
            pub = this.one('SELECT last_insert_rowid() id').id;
          }
          this.bump();
        } else if (pub) {
          this.sql.exec('DELETE FROM fatwa WHERE id=?', pub);
          pub = null;
          this.bump();
        }
      }
      this.sql.exec('UPDATE q SET ans=?, ans_at=?, ans_by=?, seen=0, pub=?, read_at=COALESCE(read_at,?) WHERE id=?', text, now, me.id, pub, now, +mm[1]);
      const t = this.one('SELECT * FROM acct WHERE id=?', q.by);
      if (t) this.send(this.topics(t)[0], 'وصل جواب سؤالك', 'افتح «اسأل الشيخ» لقراءة الجواب', 'ask');
      return json({ ok: true, pub });
    }
    mm = /^\/q\/(\d+)\/mark$/.exec(p);
    if (mm && m === 'POST') {
      if (!this.canAnswer(me)) return no('للشيخ ومن يأذن له.', 403);
      if ('star' in body) this.sql.exec('UPDATE q SET star=? WHERE id=?', body.star ? 1 : 0, +mm[1]);
      if ('pin' in body) this.sql.exec('UPDATE q SET pin=? WHERE id=?', body.pin ? 1 : 0, +mm[1]);
      if (body.read) this.sql.exec('UPDATE q SET read_at=COALESCE(read_at,?) WHERE id=?', now, +mm[1]);
      return json({ ok: true });
    }
    // the sheikh writes first to one of those who asked him
    if (p === '/q/to' && m === 'POST') {
      if (!this.canAnswer(me)) return no('للشيخ ومن يأذن له.', 403);
      const text = clean(body.text, 6000);
      const t = this.one('SELECT * FROM acct WHERE id=?', +body.id || 0);
      if (!t) return no('الحساب غير موجود.', 404);
      if (text.length < 2) return no('اكتب الرسالة أولًا.');
      this.sql.exec("INSERT INTO q(by,name,text,at,ans,ans_at,ans_by,first,read_at) VALUES(?,?,'',?,?,?,?,1,?)", t.id, t.name, now, text, now, me.id, now);
      this.send(this.topics(t)[0], 'رسالة من الشيخ', 'افتح «اسأل الشيخ» لقراءتها', 'ask');
      return json({ ok: true });
    }
    if (p === '/ready' && m === 'PUT') {
      if (!this.canAnswer(me)) return no('للشيخ ومن يأذن له.', 403);
      this.set('ready', (Array.isArray(body.list) ? body.list : []).map((x) => clean(x, 1000)).filter(Boolean).slice(0, 30));
      return json({ ready: this.get('ready', []) });
    }
    mm = /^\/q\/(\d+)$/.exec(p);
    if (mm && m === 'DELETE') {
      const q = this.one('SELECT by, pub FROM q WHERE id=?', +mm[1]);
      if (!q) return json({ ok: true });
      if (q.by !== me.id && !this.canAnswer(me)) return no('لا يُحذف إلا من صاحبه أو من الشيخ.', 403);
      if (q.pub && this.canAnswer(me) && url.searchParams.get('pub') === '1') {
        this.sql.exec('DELETE FROM fatwa WHERE id=?', q.pub);
        this.bump();
      }
      this.sql.exec('DELETE FROM q WHERE id=?', +mm[1]);
      return json({ ok: true });
    }
    if (p === '/block' && m === 'POST') {
      if (!this.canAnswer(me)) return no('للشيخ ومن يأذن له.', 403);
      const t = this.one('SELECT role FROM acct WHERE id=?', +body.id);
      if (!t) return no('الحساب غير موجود.', 404);
      if (t.role) return no('لا يُحجب حساب من أهل الإشراف.');
      this.sql.exec('UPDATE acct SET blocked=? WHERE id=?', body.on ? 1 : 0, +body.id);
      return json({ ok: true });
    }

    mm = /^\/fatwa\/(\d+)$/.exec(p);
    if (mm && m === 'DELETE') {
      if (!this.canAnswer(me)) return no('للشيخ ومن يأذن له.', 403);
      this.sql.exec('DELETE FROM fatwa WHERE id=?', +mm[1]);
      this.sql.exec('UPDATE q SET pub=NULL WHERE pub=?', +mm[1]);
      this.bump();
      return json({ ok: true });
    }

    // the durar: written, or taken from a page of a book
    if (p === '/durra' && m === 'POST') {
      if (!this.can(me, 'durar')) return no('نشر الدرر للشيخ ومن يأذن له.', 403);
      const t = clean(body.t, 4000), h = clean(body.h, 120), book = clean(body.book, 20), page = Math.max(0, Math.min(5000, parseInt(body.page) || 0));
      if (t.length < 3) return no('اكتب الدرّة أولًا.');
      if (book && !this.known(book)) return no('الكتاب غير موجود.', 404);
      let id = parseInt(body.id) || 0;
      const old = id ? this.one('SELECT at FROM durra WHERE id=?', id) : null;
      if (!id) id = Math.max(OWN, this.one('SELECT COALESCE(MAX(id),0) n FROM durra').n) + 1;
      this.sql.exec(`INSERT INTO durra(id,h,t,book,page,by,at,upd) VALUES(?,?,?,?,?,?,?,?)
        ON CONFLICT(id) DO UPDATE SET h=excluded.h, t=excluded.t, book=excluded.book, page=excluded.page, hidden=0, upd=excluded.upd`, id, h, t, book, book ? page : 0, me.id, old ? old.at : now, now);
      this.bump();
      if (!body.id && body.tell !== false) this.tell('durra', 'درّة جديدة من الشيخ', h || (t.length > 90 ? t.slice(0, 90) + '…' : t), 'd/' + id);
      return json({ ok: true, id });
    }
    mm = /^\/durra\/(\d+)$/.exec(p);
    if (mm && m === 'DELETE') {
      if (!this.can(me, 'durar')) return no('للشيخ ومن يأذن له.', 403);
      const id = +mm[1];
      // one that came with the app cannot be erased from the phones, so it is hidden on all of them
      if (id > OWN) this.sql.exec('DELETE FROM durra WHERE id=?', id);
      else this.sql.exec("INSERT INTO durra(id,t,hidden,by,at,upd) VALUES(?,'',1,?,?,?) ON CONFLICT(id) DO UPDATE SET hidden=1, upd=excluded.upd", id, me.id, now, now);
      this.sql.exec('DELETE FROM news WHERE ref=?', 'd/' + id);
      this.bump();
      return json({ ok: true });
    }

    // the books: added, and brought in new editions, all in one place
    if (p.startsWith('/shelf')) {
      if (!this.can(me, 'books')) return no('إضافة الكتب للشيخ ومن يأذن له.', 403);
      if (p === '/shelf' && m === 'GET') return json(this.library(true));
      if (p === '/shelf/up' && m === 'POST') {
        // the leave to bring one file: the store asks for it with every part
        if (!this.allow('up:' + me.id, 60)) return no('ملفات كثيرة اليوم. حاول غدًا.', 429);
        const id = rand(10);
        this.sql.exec('DELETE FROM up WHERE at<?', now - 2 * DAY);
        this.sql.exec('INSERT INTO up(id,by,at) VALUES(?,?,?)', id, me.id, now);
        return json({ id });
      }
      if (p === '/shelf/leave' && m === 'GET') return this.one('SELECT 1 x FROM up WHERE id=? AND by=?', clean(url.searchParams.get('id'), 40), me.id) ? json({ ok: true }) : no('انتهى إذن الرفع. ابدأ من جديد.', 403);
      if (p === '/shelf' && m === 'POST') {
        const file = clean(body.file, 40);
        if (!/^[0-9a-f]{20}$/.test(file) || !this.one('SELECT 1 x FROM up WHERE id=? AND by=?', file, me.id)) return no('ملف الكتاب لم يصل. ارفعه من جديد.');
        const o = await this.env.BOOKS.head(`s/${file}.pdf`);
        if (!o) return no('ملف الكتاب لم يصل كاملًا. ارفعه من جديد.');
        const cover = (await this.env.BOOKS.head(`s/${file}.jpg`)) ? 's/' + file : '';
        const n = Math.max(1, Math.min(5000, parseInt(body.n) || 1)), label = clean(body.label, 60), note = clean(body.note, 1000);
        let id = clean(body.book, 20), title;
        if (id) {
          // a new edition of a book that is there: the one before it is kept, hidden until the sheikh shows it
          if (!this.known(id)) return no('الكتاب غير موجود.', 404);
          title = this.nameOf(id) || clean(body.t, 160);
          if (Object.hasOwn(books, id) && !this.one('SELECT 1 x FROM ed WHERE book=?', id))
            this.sql.exec("INSERT INTO ed(book,label,file,n,z,cur,shown,by,at) VALUES(?,'النسخة الأولى في التطبيق',?,?,?,1,0,?,?)", id, 'b/' + id, Math.max(0, parseInt(body.was) || 0), books[id][0], me.id, 0);
          this.sql.exec('UPDATE ed SET cur=0 WHERE book=?', id);
          this.sql.exec('UPDATE book SET upd=? WHERE id=?', now, id);
        } else {
          title = clean(body.t, 160);
          if (title.length < 2) return no('اكتب اسم الكتاب.');
          id = 's' + rand(4);
          this.sql.exec('INSERT INTO book(id,t,s,c,by,at,upd) VALUES(?,?,?,?,?,?,?)', id, title, clean(body.s, 200), SECTIONS.includes(body.c) ? body.c : 'متفرقات', me.id, now, now);
        }
        this.sql.exec('INSERT INTO ed(book,label,note,file,cover,n,z,cur,shown,by,at) VALUES(?,?,?,?,?,?,?,1,1,?,?)', id, label, note, 's/' + file, cover, n, o.size, me.id, now);
        this.sql.exec('DELETE FROM up WHERE id=?', file);
        this.bump();
        if (body.tell !== false) this.tell(body.book ? 'edition' : 'book', body.book ? 'نسخة جديدة منقّحة' : 'كتاب جديد للشيخ', title, 'k/' + id);
        return json({ ok: true, id });
      }
      mm = /^\/shelf\/ed\/(\d+)$/.exec(p);
      if (mm) {
        const e = this.one('SELECT * FROM ed WHERE id=?', +mm[1]);
        if (!e) return no('النسخة غير موجودة.', 404);
        if (m === 'PUT') {
          if (body.cur) {
            this.sql.exec('UPDATE ed SET cur=0 WHERE book=?', e.book);
            this.sql.exec('UPDATE ed SET cur=1 WHERE id=?', e.id);
          }
          if ('shown' in body) this.sql.exec('UPDATE ed SET shown=? WHERE id=?', body.shown ? 1 : 0, e.id);
          if ('label' in body) this.sql.exec('UPDATE ed SET label=? WHERE id=?', clean(body.label, 60), e.id);
          if ('note' in body) this.sql.exec('UPDATE ed SET note=? WHERE id=?', clean(body.note, 1000), e.id);
          this.bump();
          return json({ ok: true });
        }
        if (m === 'DELETE') {
          if (e.cur) return no('هذه هي النسخة المعروضة الآن. اجعل غيرها المعروضة أولًا.');
          if (!e.file.startsWith('s/')) return no('النسخة الأولى لا تُحذف، ويمكنك إخفاؤها.');
          this.sql.exec('DELETE FROM ed WHERE id=?', e.id);
          await this.env.BOOKS.delete([e.file + '.pdf', e.file + '.jpg']);
          this.bump();
          return json({ ok: true });
        }
      }
      mm = /^\/shelf\/([bs][0-9a-f]{2,8})$/.exec(p);
      if (mm) {
        const id = mm[1], b = this.one('SELECT * FROM book WHERE id=?', id);
        if (!b && !Object.hasOwn(books, id)) return no('الكتاب غير موجود.', 404);
        if (m === 'PUT') {
          const t = clean(body.t ?? (b ? b.t : ''), 160);
          if (t.length < 2) return no('اكتب اسم الكتاب.');
          const s = clean(body.s ?? (b ? b.s : ''), 200), c = SECTIONS.includes(body.c) ? body.c : b ? b.c : 'متفرقات', shown = 'shown' in body ? (body.shown ? 1 : 0) : b ? b.shown : 1;
          this.sql.exec(`INSERT INTO book(id,t,s,c,own,shown,by,at,upd) VALUES(?,?,?,?,0,?,?,?,?)
            ON CONFLICT(id) DO UPDATE SET t=excluded.t, s=excluded.s, c=excluded.c, shown=excluded.shown, upd=excluded.upd`, id, t, s, c, shown, me.id, now, now);
          this.bump();
          return json({ ok: true });
        }
        if (m === 'DELETE') {
          if (!b || !b.own) return no('كتب التطبيق الأولى لا تُحذف، ويمكنك إخفاؤها.');
          const files = this.all('SELECT file FROM ed WHERE book=?', id).flatMap((e) => [e.file + '.pdf', e.file + '.jpg']);
          this.sql.exec('DELETE FROM ed WHERE book=?', id);
          this.sql.exec('DELETE FROM likes WHERE book=?', id);
          this.sql.exec('DELETE FROM news WHERE ref=?', 'k/' + id);
          this.sql.exec("UPDATE durra SET book='', page=0 WHERE book=?", id);
          this.sql.exec('DELETE FROM book WHERE id=?', id);
          if (files.length) await this.env.BOOKS.delete(files);
          this.bump();
          return json({ ok: true });
        }
      }
      return no('غير موجود.', 404);
    }

    // from here: the developer and the sheikh
    if (!boss) return no('هذه الصفحة للمطوّر والشيخ.', 403);
    if (p === '/config' && m === 'PUT') {
      if ('ask' in body) this.set('ask', !!body.ask);
      if ('tone' in body) this.set('tone', body.tone == null ? null : Math.max(0, Math.min(40, parseInt(body.tone) || 0)));
      if ('limit' in body) this.set('limit', Math.max(1, Math.min(50, parseInt(body.limit) || 5)));
      if ('word' in body) this.set('word', clean(body.word, 400));
      return json({ config: this.config() });
    }
    // a word from the sheikh to every phone
    if (p === '/tell' && m === 'POST') {
      const title = clean(body.title, 80), t = clean(body.text, 400);
      if (title.length < 2) return no('اكتب عنوان الإشعار.');
      if (!this.allow('tell', 10)) return no('أُرسلت 10 إشعارات اليوم، وهذا حدّ اليوم.', 429);
      this.tell('word', title, t, '');
      this.bump();
      return json({ ok: true, push: !!this.env.FCM_SA });
    }
    if (p === '/stats' && m === 'GET') {
      const d0 = Math.floor(now / DAY) * DAY;
      const n = (q, ...a) => this.one(q, ...a).n;
      return json({
        accounts: n('SELECT COUNT(*) n FROM acct'), today: n('SELECT COUNT(*) n FROM acct WHERE created>=?', d0), seen: n('SELECT COUNT(*) n FROM acct WHERE seen>=?', d0),
        week: n('SELECT COUNT(*) n FROM acct WHERE seen>=?', now - 7 * DAY), q: n('SELECT COUNT(*) n FROM q'), open: n('SELECT COUNT(*) n FROM q WHERE ans_at IS NULL'),
        answered: n('SELECT COUNT(*) n FROM q WHERE ans_at IS NOT NULL'), qToday: n('SELECT COUNT(*) n FROM q WHERE at>=?', d0),
        staff: n("SELECT COUNT(*) n FROM acct WHERE role IN ('sheikh','mod')"), blocked: n('SELECT COUNT(*) n FROM acct WHERE blocked=1'),
        likes: n('SELECT COUNT(*) n FROM likes'), durar: n('SELECT COUNT(*) n FROM durra WHERE hidden=0'), books: n('SELECT COUNT(*) n FROM book WHERE own=1'), push: !!this.env.FCM_SA,
      });
    }
    if (p === '/staff' && m === 'GET') {
      return json({
        list: this.all("SELECT id, name, role, perms, seen, email FROM acct WHERE role<>'' ORDER BY CASE role WHEN 'dev' THEN 0 WHEN 'sheikh' THEN 1 ELSE 2 END, id").map((a) => ({ ...this.face(a), seen: a.seen })),
        // those added by an e-mail that has not signed in yet
        pending: this.all(`SELECT email, role, perms, at FROM grants ${dev ? '' : "WHERE role='mod'"} ORDER BY at DESC LIMIT 100`).map((g) => ({ ...g, perms: g.perms ? g.perms.split(',') : [] })),
      });
    }
    if (p === '/grant' && m === 'DELETE') {
      const email = mailOf(url.searchParams.get('email'));
      this.sql.exec(`DELETE FROM grants WHERE email=? ${dev ? '' : "AND role='mod'"}`, email);
      return json({ ok: true });
    }
    if (p === '/staff' && m === 'POST') {
      const role = body.role === 'sheikh' ? 'sheikh' : body.role === 'mod' ? 'mod' : '';
      const perms = (Array.isArray(body.perms) ? body.perms : []).filter((x) => PERMS.includes(x)).join(',');
      let t;
      if (body.email != null) {
        const email = mailOf(body.email);
        if (!email) return no('اكتب البريد كاملًا وصحيحًا.');
        if ((await sha(email)) === DEV_MAIL_HASH) return no('هذا بريد المطوّر، وحسابه لا يُغيَّر من هنا.');
        if (role === 'sheikh' && !dev) return no('إضافة الشيخ وإزالته للمطوّر.', 403);
        t = this.one('SELECT * FROM acct WHERE email=?', email);
        if (!t) {
          // he has not signed in yet: the place waits for him, and he takes it the moment he signs in
          const g = this.one('SELECT role FROM grants WHERE email=?', email);
          if (g && g.role === 'sheikh' && !dev) return no('إضافة الشيخ وإزالته للمطوّر.', 403);
          if (!role) this.sql.exec('DELETE FROM grants WHERE email=?', email);
          else {
            if (this.one('SELECT COUNT(*) n FROM grants').n >= 200) return no('المنتظرون كثيرون. احذف بعضهم أولًا.');
            this.sql.exec('INSERT INTO grants(email,role,perms,by,at) VALUES(?,?,?,?,?) ON CONFLICT(email) DO UPDATE SET role=excluded.role, perms=excluded.perms, by=excluded.by, at=excluded.at',
              email, role, role === 'mod' ? perms : '', me.id, now);
          }
          return json({ ok: true, pending: !!role });
        }
      } else {
        t = this.one('SELECT * FROM acct WHERE id=?', parseInt(body.id) || 0);
        if (!t) return no('لا يوجد حساب بهذا الرقم. الرقم يظهر لصاحبه في «حسابي».', 404);
      }
      if (t.role === 'dev') return no('حساب المطوّر لا يُغيَّر من هنا.');
      if (!dev && (role === 'sheikh' || t.role === 'sheikh')) return no('إضافة الشيخ وإزالته للمطوّر.', 403);
      this.sql.exec('UPDATE acct SET role=?, perms=?, blocked=0 WHERE id=?', role, role === 'mod' ? perms : '', t.id);
      return json({ ok: true });
    }
    if (p === '/invites' && m === 'GET') {
      const list = this.all(`SELECT i.code, i.role, i.perms, i.note, i.created, i.used_by, i.used_at, a.name used_name FROM invite i LEFT JOIN acct a ON a.id=i.used_by
        ${dev ? '' : 'WHERE i.by=' + me.id} ORDER BY i.created DESC LIMIT 100`);
      return json({ list });
    }
    if (p === '/invites' && m === 'POST') {
      const role = body.role === 'sheikh' ? 'sheikh' : 'mod';
      if (role === 'sheikh' && !dev) return no('دعوة الشيخ يصنعها المطوّر.', 403);
      if (this.one('SELECT COUNT(*) n FROM invite WHERE by=? AND used_by IS NULL', me.id).n >= 30) return no('عندك دعوات كثيرة لم تُستعمل. احذف بعضها أولًا.');
      const perms = role === 'mod' ? (Array.isArray(body.perms) ? body.perms : ['ask']).filter((x) => PERMS.includes(x)).join(',') : '';
      const code = rand(9);
      this.sql.exec('INSERT INTO invite(code,role,perms,note,by,created) VALUES(?,?,?,?,?,?)', code, role, perms, clean(body.note, 60), me.id, now);
      return json({ code, link: url.origin + '/j/' + code });
    }
    mm = /^\/invites\/([0-9a-f]+)$/.exec(p);
    if (mm && m === 'DELETE') {
      this.sql.exec(`DELETE FROM invite WHERE code=? AND used_by IS NULL ${dev ? '' : 'AND by=' + me.id}`, mm[1]);
      return json({ ok: true });
    }
    return no('غير موجود.', 404);
  }
}
