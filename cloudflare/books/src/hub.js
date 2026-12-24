// The people of the app and «اسأل الشيخ»: accounts kept by a key on the phone, to which a reader may tie his
// e-mail (proved by Firebase sign-in, so the same account opens on another phone); the developer, the sheikh
// and his supervisors, invitations, and the questions with their answers.
// All of it lives in one small database inside this Durable Object.
import { DurableObject } from 'cloudflare:workers';

// the developer's own code opens his panel; only its fingerprint is written here
const DEV_HASH = 'c5433c35723fa88fce6a4e1e35a08226eb14e16b485006492e9510747e25e029';
// the developer's e-mail: whoever proves it is his own is the developer; only its fingerprint is written here
const DEV_MAIL_HASH = 'c4803431520062db14e0a60740a5ad9f6e8eace849fffe61ba7ce2536b31ddbe';
const RANK = { '': 0, mod: 1, sheikh: 2, dev: 3 };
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
const PERMS = ['ask'];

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
    // the e-mail came after the first accounts
    try {
      this.sql.exec('ALTER TABLE acct ADD COLUMN email TEXT');
    } catch {
      // it is there already
    }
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
    return { ask: !!this.get('ask', false), tone: this.get('tone', null) };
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
      if (t.length > 20000) return no('الرسالة أطول مما يُقبل.', 413);
      try {
        body = t ? JSON.parse(t) : {};
      } catch {
        return no('طلب غير مفهوم.');
      }
    }

    if (p === '/config' && m === 'GET') return json({ config: this.config() });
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
    const me = kh ? this.one('SELECT * FROM acct WHERE kh=?', kh) || this.one('SELECT a.* FROM keys k JOIN acct a ON a.id=k.id WHERE k.kh=?', kh) : null;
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
      return json({ me: this.face(me), config: this.config(), counts: this.counts(me) });
    }
    if (p === '/me' && m === 'PUT') {
      const name = clean(body.name, 40);
      this.sql.exec('UPDATE acct SET name=? WHERE id=?', name, me.id);
      this.sql.exec('UPDATE q SET name=? WHERE by=?', name, me.id);
      return json({ me: this.face({ ...me, name }) });
    }
    if (p === '/me' && m === 'DELETE') {
      this.sql.exec('DELETE FROM q WHERE by=?', me.id);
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
      if (!this.allow('q:' + me.id, 5)) return no('أرسلت 5 أسئلة اليوم، وهذا حدّ اليوم الواحد. أرسل ما بقي غدًا.', 429);
      const name = body.name != null ? clean(body.name, 40) : me.name;
      if (name !== me.name) this.sql.exec('UPDATE acct SET name=? WHERE id=?', name, me.id);
      this.sql.exec('INSERT INTO q(by,name,text,at) VALUES(?,?,?,?)', me.id, name, text, now);
      return json({ ok: true, id: this.one('SELECT last_insert_rowid() id').id });
    }
    if (p === '/q/mine' && m === 'GET') {
      const list = this.all('SELECT id, text, at, ans, ans_at FROM q WHERE by=? ORDER BY id DESC LIMIT 100', me.id);
      this.sql.exec('UPDATE q SET seen=1 WHERE by=? AND ans_at IS NOT NULL', me.id);
      return json({ list });
    }
    if (p === '/q/inbox' && m === 'GET') {
      if (!this.canAnswer(me)) return no('هذه الصفحة للشيخ ومن يأذن له.', 403);
      const open = url.searchParams.get('open') !== '0';
      const before = parseInt(url.searchParams.get('before') || '0') || 0;
      const list = this.all(
        `SELECT q.id, q.by, q.name, q.text, q.at, q.ans, q.ans_at, COALESCE(a.blocked,0) blocked FROM q LEFT JOIN acct a ON a.id=q.by
         WHERE q.ans_at IS ${open ? '' : 'NOT'} NULL ${before ? 'AND q.id < ' + before : ''} ORDER BY q.id ${open ? 'ASC' : 'DESC'} LIMIT 50`);
      return json({ list, counts: this.counts(me) });
    }
    let mm = /^\/q\/(\d+)\/answer$/.exec(p);
    if (mm && m === 'POST') {
      if (!this.canAnswer(me)) return no('الجواب للشيخ ومن يأذن له.', 403);
      const text = clean(body.text, 6000);
      if (text.length < 2) return no('اكتب الجواب أولًا.');
      if (!this.one('SELECT 1 x FROM q WHERE id=?', +mm[1])) return no('السؤال غير موجود.', 404);
      this.sql.exec('UPDATE q SET ans=?, ans_at=?, ans_by=?, seen=0 WHERE id=?', text, now, me.id, +mm[1]);
      return json({ ok: true });
    }
    mm = /^\/q\/(\d+)$/.exec(p);
    if (mm && m === 'DELETE') {
      const q = this.one('SELECT by FROM q WHERE id=?', +mm[1]);
      if (!q) return json({ ok: true });
      if (q.by !== me.id && !this.canAnswer(me)) return no('لا يُحذف إلا من صاحبه أو من الشيخ.', 403);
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

    // from here: the developer and the sheikh
    if (!boss) return no('هذه الصفحة للمطوّر والشيخ.', 403);
    if (p === '/config' && m === 'PUT') {
      if ('ask' in body) this.set('ask', !!body.ask);
      if ('tone' in body) this.set('tone', body.tone == null ? null : Math.max(0, Math.min(40, parseInt(body.tone) || 0)));
      return json({ config: this.config() });
    }
    if (p === '/stats' && m === 'GET') {
      const d0 = Math.floor(now / DAY) * DAY;
      const n = (q, ...a) => this.one(q, ...a).n;
      return json({
        accounts: n('SELECT COUNT(*) n FROM acct'), today: n('SELECT COUNT(*) n FROM acct WHERE created>=?', d0), seen: n('SELECT COUNT(*) n FROM acct WHERE seen>=?', d0),
        week: n('SELECT COUNT(*) n FROM acct WHERE seen>=?', now - 7 * DAY), q: n('SELECT COUNT(*) n FROM q'), open: n('SELECT COUNT(*) n FROM q WHERE ans_at IS NULL'),
        answered: n('SELECT COUNT(*) n FROM q WHERE ans_at IS NOT NULL'), qToday: n('SELECT COUNT(*) n FROM q WHERE at>=?', d0),
        staff: n("SELECT COUNT(*) n FROM acct WHERE role IN ('sheikh','mod')"), blocked: n('SELECT COUNT(*) n FROM acct WHERE blocked=1'),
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
