// The sheikh's site: its first page, the books, the durar, the page each shared link opens, and the few
// pages the app needs (privacy, deleting an account, an invitation).
import cat from './catalog.json';
import durar from './durar.json';
import arts from './articles.json';

const APP = 'الشيخ فيصل الحاشدي';
const FULL = 'الشيخ فيصل بن عبده قائد الحاشدي';
const IOS = 'https://apps.apple.com/app/id6851147810';
const PLAY = 'https://play.google.com/store/apps/details?id=com.abualathari.alhashidi';
const PLAY_OPEN = false; // turned on when the app is open to everyone on Google Play
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const booksOf = (n) => (n === 1 ? 'كتاب واحد' : n === 2 ? 'كتابان' : n <= 10 ? `${n} كتب` : `${n} كتابًا`);
const CSS = `:root{--bg:#f6f1e8;--card:#fff;--ink:#2a1d12;--mut:#8a7a68;--tone:#7c4a26;--soft:#f3ebdd}
@media(prefers-color-scheme:dark){:root{--bg:#000;--card:#1c1c1e;--ink:#f2ece2;--mut:#a79c8d;--tone:#dcb083;--soft:#2a2622}}
*{box-sizing:border-box}@font-face{font-family:T;src:url(/i/t5.woff2);font-weight:500;font-display:swap}@font-face{font-family:T;src:url(/i/t8.woff2);font-weight:800;font-display:swap}
@font-face{font-family:A;src:url(/i/a.woff2);font-display:swap}
body{margin:0;font-family:T,-apple-system,"Segoe UI",Tahoma,sans-serif;font-weight:500;background:var(--bg);color:var(--ink);line-height:1.9}
main{max-width:960px;margin:0 auto;padding:22px 18px 70px}main.thin{max-width:620px}a{color:var(--tone);text-decoration:none}
h1{font-size:27px;margin:6px 0 2px;line-height:1.5;font-weight:800}h2{font-size:20px;margin:26px 0 10px;font-weight:800}
header{display:flex;align-items:center;gap:14px;max-width:960px;margin:0 auto;padding:16px 18px 0}header img{width:46px;height:46px;border-radius:13px}header b{font-size:18px;font-weight:800;color:var(--ink)}
header nav{margin-inline-start:auto;display:flex;gap:16px;font-weight:800;font-size:15px}
.card{background:var(--card);border-radius:22px;padding:18px 20px;margin:14px 0;box-shadow:0 2px 14px rgba(60,30,10,.07)}
.code{direction:ltr;font:600 20px ui-monospace,Menlo,monospace;background:var(--soft);border-radius:14px;padding:12px;text-align:center;word-break:break-all;user-select:all}
button,.btn{font:inherit;font-weight:800;border:0;border-radius:26px;padding:11px 22px;color:#fff;background:linear-gradient(225deg,#8b5a27,#7c3f30);display:block;width:100%;margin-top:12px;text-align:center;cursor:pointer}
.btn.soft{background:var(--soft);color:var(--ink)}.two{display:grid;grid-template-columns:1fr 1fr;gap:10px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(128px,1fr));gap:24px 18px}.grid a{color:var(--ink);font-weight:800;font-size:14.5px;line-height:1.5}
.cov{display:block;width:100%;aspect-ratio:1/1.43;object-fit:cover;object-position:top;border-radius:4px;box-shadow:0 6px 16px rgba(40,20,5,.24);margin-bottom:10px;background:var(--soft)}
.q{font-family:A,"Amiri",serif;font-size:21px;line-height:2;white-space:pre-line}.mut,small{color:var(--mut);font-size:14px}ol{padding-inline-start:22px;margin:6px 0}
.big{width:190px;margin:10px auto 18px}.mid{text-align:center}.src{font-weight:800;font-size:14.5px}footer{max-width:960px;margin:0 auto;padding:0 18px 50px;color:var(--mut);font-size:14px;text-align:center}`;
/** One page of the site. [o]: what a message shows when the link is sent (its picture, its words, its way into the app). */
const page = (title, body, o = {}) => new Response(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(title)}</title><meta name="description" content="${esc(o.desc || 'كتب ' + FULL + ' وترجمته ودرره')}">
<meta property="og:site_name" content="${APP}"><meta property="og:type" content="${o.type || 'website'}"><meta property="og:title" content="${esc(o.title || title)}"><meta property="og:description" content="${esc(o.desc || 'كتبه، وترجمته، ودرره')}">
${o.image ? `<meta property="og:image" content="${esc(o.image)}"><meta name="twitter:card" content="${o.wide ? 'summary_large_image' : 'summary'}">` : ''}${o.url ? `<meta property="og:url" content="${esc(o.url)}"><link rel="canonical" href="${esc(o.url)}">` : ''}
<meta name="apple-itunes-app" content="app-id=6851147810${o.url ? ', app-argument=' + esc(o.url) : ''}"><link rel="icon" href="/i/icon.png"><style>${CSS}@media(max-width:460px){header b{font-size:15px;white-space:nowrap}header nav{gap:11px;font-size:13px}header nav a{font-size:13px}}</style></head><body>
<header><a href="/"><img src="/i/icon.png" alt=""></a><a href="/"><b>${APP}</b></a><nav><a href="/books">الكتب</a><a href="/durar">الدرر</a><a href="/articles">المقالات</a></nav></header>
<main class="${o.thin ? 'thin' : ''}">${body}</main><footer><a href="/privacy">سياسة الخصوصية</a> · <a href="https://t.me/alhsaar4">تواصل مع المطوّر</a></footer></body></html>`,
  { status: o.status || 200, headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': o.age ? `public, max-age=${o.age}` : 'no-store' } });
const shell = (title, body) => page(title, body, { thin: true });

/** The books and the durar as they are now: what came with the app, and over it what the sheikh added or changed. */
async function lib(req, env) {
  let d = {};
  try {
    d = await (await env.HUB.get(env.HUB.idFromName('main')).fetch(new Request(new URL('/api/lib', req.url)))).json();
  } catch {}
  const org = new URL(req.url).origin, off = new Set(d.off || []), byId = new Map();
  for (const b of cat) byId.set(b.id, { ...b, pdf: `/b/${b.id}.pdf`, cover: `/c/${b.id}.jpg` });
  for (const b of d.books || []) byId.set(b.id, { ...(byId.get(b.id) || {}), id: b.id, t: b.t, s: b.s, c: b.c, at: b.own ? b.at : 0 });
  for (const [id, l] of Object.entries(d.eds || {})) {
    const b = byId.get(id), e = l.find((x) => x.cur);
    if (!b || !e) continue;
    b.pdf = `/${e.file}.pdf`;
    if (e.n) b.n = e.n;
    if (e.cover) b.cover = `/${e.cover}.jpg`;
    b.note = e.note;
  }
  const hidden = new Set(d.hidden || []);
  const was = new Map(durar.map((x) => [x.id, x]));
  const own = (d.durar || []).map((x) => ({ id: x.id, h: x.h, t: x.t, b: x.book, p: x.page, o: was.has(x.id) ? was.get(x.id).o : 1 }));
  const mine = new Set(own.map((x) => x.id));
  return { org, hidden, likes: d.likes || {}, books: [...byId.values()].filter((b) => !off.has(b.id)), byId, durar: [...own, ...durar.filter((x) => !hidden.has(x.id) && !mine.has(x.id))] };
}
const stores = `<div class="two"><a class="btn" href="${IOS}">تطبيق الآيفون</a>${PLAY_OPEN ? `<a class="btn soft" href="${PLAY}">تطبيق أندرويد</a>` : '<span class="btn soft">أندرويد: قريبًا</span>'}</div>`;
const tile = (b) => `<a href="/k/${b.id}"><img class="cov" loading="lazy" src="${b.cover}" alt="غلاف ${esc(b.t)}">${esc(b.t)}</a>`;
const pearl = (l, x, link = true) => {
  const b = x.b && l.byId.get(x.b);
  return `<div class="card">${x.h ? `<b class="src">${esc(x.h)}</b>` : ''}<div class="q">${esc(x.t)}</div><div class="src">${b ? `<a href="/k/${b.id}">من كتاب «${esc(b.t)}»${x.p ? '، صفحة ' + x.p : ''}</a>` : x.o ? APP : 'من منتقيات الشيخ'}${link ? ` · <a href="/d/${x.id}">رابط الدرّة</a>` : ''}</div></div>`;
};

export async function homePage(req, env) {
  const l = await lib(req, env), day = Math.floor(Date.now() / 86400000);
  const own = l.durar.filter((x) => x.o && x.t.length < 420), pick = [0, 1, 2].map((i) => own[(day * 3 + i) % own.length]).filter(Boolean);
  const fresh = l.books.filter((b) => b.at).sort((a, b) => b.at - a.at).slice(0, 6), show = fresh.length ? fresh : [...l.books].sort((a, b) => (l.likes[b.id] || 0) - (l.likes[a.id] || 0)).slice(0, 12);
  return page(APP, `<h1>${FULL}</h1><p class="mut">كتبه، ودرره، ومقالاته في مكان واحد.</p>${stores}
<h2>${fresh.length ? 'جديد الكتب' : 'من كتب الشيخ'}</h2><div class="grid">${show.map(tile).join('')}</div><a class="btn" href="/books">كل الكتب: ${booksOf(l.books.length)}</a>
<h2>من درر الشيخ</h2>${pick.map((x) => pearl(l, x)).join('')}<a class="btn soft" href="/durar">المزيد من الدرر</a>
<h2>من المقالات</h2>${rows(arts.filter((a) => !l.hidden.has(a.id)).slice(0, 5))}<a class="btn soft" href="/articles">كل المقالات</a>`, { image: l.org + '/i/share.jpg', wide: true, url: l.org + '/' });
}

export async function booksPage(req, env) {
  const l = await lib(req, env), by = new Map();
  for (const b of l.books) by.set(b.c, [...(by.get(b.c) || []), b]);
  return page('كتب ' + APP, `<h1>كتب الشيخ</h1><p class="mut">${booksOf(l.books.length)}</p>${[...by].map(([c, bs]) => `<h2>${esc(c)}</h2><div class="grid">${bs.map(tile).join('')}</div>`).join('')}`,
    { image: l.org + '/i/share.jpg', wide: true, url: l.org + '/books', desc: `${booksOf(l.books.length)} ل${FULL}، تُقرأ وتُنزَّل مجانًا` });
}

export async function durarPage(req, env) {
  const l = await lib(req, env), n = Math.max(1, parseInt(new URL(req.url).searchParams.get('n')) || 1), own = l.durar.filter((x) => x.o), part = own.slice((n - 1) * 30, n * 30);
  return page('درر ' + APP, `<h1>من درر الشيخ</h1>${part.map((x) => pearl(l, x)).join('') || '<p>لا مزيد.</p>'}<div class="two">${n > 1 ? `<a class="btn soft" href="/durar?n=${n - 1}">السابق</a>` : '<span></span>'}${own.length > n * 30 ? `<a class="btn" href="/durar?n=${n + 1}">التالي</a>` : ''}</div>`,
    { thin: true, image: l.org + '/i/share.jpg', wide: true, url: l.org + '/durar' });
}

const rows = (l) => `<div class="card">${l.map((a) => `<a href="/a/${a.id}" style="display:block;padding:9px 0"><b>${esc(a.h)}</b></a>`).join('')}</div>`;

export async function articlesPage(req, env) {
  const l = await lib(req, env), all = arts.filter((a) => !l.hidden.has(a.id)), n = Math.max(1, parseInt(new URL(req.url).searchParams.get('n')) || 1), part = all.slice((n - 1) * 40, n * 40);
  return page('مقالات ' + APP, `<h1>المقالات</h1>${part.length ? rows(part) : '<p>لا مزيد.</p>'}<div class="two">${n > 1 ? `<a class="btn soft" href="/articles?n=${n - 1}">السابق</a>` : '<span></span>'}${all.length > n * 40 ? `<a class="btn soft" href="/articles?n=${n + 1}">التالي</a>` : '<span></span>'}</div>`,
    { thin: true, image: l.org + '/i/share.jpg', wide: true, url: l.org + '/articles' });
}

export async function articlePage(req, env, id) {
  const l = await lib(req, env), a = arts.find((x) => String(x.id) === id && !l.hidden.has(x.id));
  const r = a && await env.ASSETS.fetch(new Request(new URL(`/a/${id}.txt`, req.url)));
  if (!r || !r.ok) return lostPage();
  const t = await r.text();
  return page(`${a.h} - ${APP}`, `<h1>${esc(a.h)}</h1><div class="card"><div class="q">${esc(t)}</div></div><a class="btn soft" href="/articles">كل المقالات</a>${stores}`,
    { thin: true, type: 'article', title: a.h, desc: t.replace(/\s+/g, ' ').slice(0, 280), image: l.org + '/i/icon.png', url: `${l.org}/a/${id}` });
}

/** Tries to open the app first; whoever does not have it stays on the page. */
const opener = (path) => `<a class="btn" href="alhashidi://${path}">افتحه في التطبيق</a>`;

export async function bookPage(req, env, path) {
  const [id, p] = path.split('/'), l = await lib(req, env), b = l.books.find((x) => x.id === id);
  if (!b) return lostPage();
  const at = parseInt(p) || 0, ds = l.durar.filter((x) => x.b === id).slice(0, 5), url = `${l.org}/k/${id}${at ? '/' + at : ''}`;
  return page(`${b.t} - ${APP}`, `<div class="mid"><img class="cov big" src="${b.cover}" alt="غلاف ${esc(b.t)}"><h1>${esc(b.t)}</h1>${b.s ? `<div>${esc(b.s)}</div>` : ''}<div class="mut">تأليف ${FULL}</div><div class="mut">${esc(b.c)}${b.n ? ` · ${b.n} صفحة` : ''}</div></div>
${opener(`k/${id}${at ? '/' + at : ''}`)}<a class="btn soft" href="${b.pdf}${at ? '#page=' + at : ''}">اقرأه هنا${at ? ' من الصفحة ' + at : ''} (PDF)</a>${stores}${b.note ? `<div class="card"><h2 style="margin-top:0">عن هذه النسخة</h2>${esc(b.note)}</div>` : ''}
${ds.length ? `<h2>درر من هذا الكتاب</h2>${ds.map((x) => pearl(l, x)).join('')}` : ''}`,
    { thin: true, type: 'book', title: b.t, desc: `${b.s ? b.s + ' · ' : ''}تأليف ${FULL}`, image: l.org + b.cover, url });
}

export async function durraPage(req, env, id) {
  const l = await lib(req, env), x = l.durar.find((d) => String(d.id) === id);
  if (!x) return lostPage();
  const b = x.b && l.byId.get(x.b);
  return page((x.h || 'من درر الشيخ') + ' - ' + APP, `<h1>${x.o ? 'من درر الشيخ' : 'من منتقيات الشيخ'}</h1>${pearl(l, x, false)}${opener('d/' + id)}${stores}`,
    { thin: true, type: 'article', title: x.h || (x.o ? 'من درر ' + APP : 'من منتقيات ' + APP), desc: x.t.replace(/\s+/g, ' ').slice(0, 280), image: b ? l.org + b.cover : l.org + '/i/icon.png', url: `${l.org}/d/${id}` });
}

export const lostPage = () => page('غير موجود - ' + APP, `<h1>هذه الصفحة غير موجودة</h1><p>ربما حُذف ما كان فيها، أو نقص شيء من الرابط.</p><a class="btn" href="/">إلى الصفحة الأولى</a>`, { thin: true, status: 404 });

// what tells the phones that links of this site open in the app
export const linksApple = () => Response.json({ applinks: { details: [{ appIDs: ['373H2CNKHF.com.abualathari.alhashidi'], components: [{ '/': '/k/*' }, { '/': '/d/*' }] }] } });
// the upload key's print, and the print of the key Google Play signs with
const PRINTS = ['6F:77:50:4C:D8:8E:BF:05:F5:7E:8D:7B:C3:0B:05:31:52:C1:57:61:F1:07:34:E4:7A:CD:13:77:36:71:FD:68', 'BA:97:3A:12:18:BA:46:45:78:23:78:13:9F:D9:77:EC:35:B8:E5:2F:1E:46:AD:B5:99:C3:19:A4:8B:20:F0:12'];
export const linksGoogle = () => Response.json([{ relation: ['delegate_permission/common.handle_all_urls'], target: { namespace: 'android_app', package_name: 'com.abualathari.alhashidi', sha256_cert_fingerprints: PRINTS } }]);

export const privacyPage = () => shell('سياسة الخصوصية - ' + APP, `<h1>سياسة الخصوصية</h1><small>تطبيق «${APP}»</small>
<div class="card"><h2>القراءة بلا حساب</h2><p>تصفح الكتب والترجمة والدرر والمقالات لا يحتاج حسابًا، ولا يُجمع فيه شيء عنك. محفوظاتك وعلاماتك وموضع توقفك واختيارك للمظهر تبقى في جوالك.</p></div>
<div class="card"><h2>«اسأل الشيخ»</h2><p>إذا أرسلت سؤالًا يُنشأ لك حساب في التطبيق: رقم حساب، ومفتاح يبقى في جوالك، والاسم الذي تكتبه إن كتبت اسمًا. لا نطلب رقم هاتف، والبريد اختياري.</p>
<p>يُحفظ نص سؤالك وجوابه في خادم التطبيق. لا يقرأ الأسئلة إلا الشيخ ومن يأذن له من مشرفيه.</p></div>
<div class="card"><h2>الدخول بالبريد (اختياري)</h2><p>إن سجّلت الدخول ببريدك الإلكتروني حُفظ بريدك مع حسابك، ليعود حسابك كما هو إذا غيّرت جوالك، وليُعرف به الشيخ ومشرفوه. الدخول يتم عبر خدمة Firebase Authentication من Google: كلمة المرور تُحفظ عندها مشفّرة ولا تصل إلى خادم التطبيق. لا نرسل إلى بريدك إلا رسالة التفعيل، ورسالة تغيير كلمة المرور إذا طلبتها.</p></div>
<div class="card"><h2>الإعجاب والاقتباس والإشعارات</h2><p>حين تضغط الإعجاب على كتاب يُنشأ لك رقم حساب بلا اسم ولا بريد، ليُحسب لك إعجاب واحد؛ ويرى الناس العدد ولا يرون من أعجبه. اقتباساتك تبقى في جوالك وحده. الإشعارات اختيارية، وتصل عبر خدمة Firebase Cloud Messaging من Google، ولها رمز لجوالك تستعمله الخدمة للتوصيل فقط، وتوقفها متى شئت من الإعدادات.</p></div>
<div class="card"><h2>إذا نشر الشيخ جوابًا</h2><p>قد ينشر الشيخ سؤالًا وجوابه ليستفيد الناس، بلا اسمك ولا رقمك ولا بريدك.</p></div>
<div class="card"><h2>حذف حسابك</h2><p>من «المزيد» ثم «حسابي» ثم «حذف الحساب»: يُحذف حسابك وبريدك وأسئلتك وأجوبتها نهائيًا. <a href="/delete">تفاصيل الحذف</a>.</p></div>
<div class="card"><h2>ما لا نفعله</h2><p>لا إعلانات، ولا تتبّع، ولا بيع للمعلومات، ولا مشاركة لها مع أحد.</p></div>
<div class="card"><h2>الشبكة</h2><p>تُستعمل الشبكة لإحضار الكتاب الذي تفتحه إلى جوالك، ولإرسال الأسئلة واستقبال أجوبتها.</p></div>
<p>لأي سؤال عن الخصوصية: <a href="https://t.me/alhsaar4">تواصل مع المطوّر</a>.</p>
<hr><div dir="ltr" style="text-align:left"><h2>Privacy Policy (English summary)</h2><p>Reading books, the biography and articles needs no account and collects nothing. If you send a question through “Ask the Sheikh”, the app creates an account (an account number and a key stored on your device, plus a display name if you type one) and stores your question and its answer on our server. Signing in with an e-mail address and password is optional: it is handled by Google's Firebase Authentication (the password never reaches our server), and your e-mail address is stored with your account so the account can be restored on another phone and so the sheikh and his helpers are recognised. We send only the confirmation e-mail and, on request, the password-reset e-mail. Liking a book creates an anonymous account number so each person counts once; readers see only the total. Quotes you save stay on your device. Notifications are optional and are delivered through Firebase Cloud Messaging, which uses a device token for delivery only. The sheikh may publish a question with its answer without the asker's name or number. We ask for no phone number. Questions are read only by the sheikh and the helpers he allows. You can delete your account, your e-mail address and all your questions at any time from More → My account → Delete account. No ads, no tracking, no data sharing.</p></div>`);

export const deletePage = () => shell('حذف الحساب - ' + APP, `<h1>حذف الحساب وبياناته</h1><small>تطبيق «${APP}»</small>
<div class="card"><h2>من داخل التطبيق</h2><ol><li>افتح التطبيق ثم «المزيد».</li><li>اختر «حسابي».</li><li>اضغط «حذف الحساب» ثم أكّد.</li></ol><p>يُحذف فورًا ونهائيًا: رقم حسابك، واسمك إن كتبته، وبريدك الإلكتروني وتسجيل دخولك إن كنت سجّلت به، وإعجاباتك، وكل أسئلتك وأجوبتها. لا يبقى منها شيء في الخادم.</p></div>
<div class="card"><h2>إن لم تستطع فتح التطبيق</h2><p>راسل المطوّر واذكر رقم حسابك، فيُحذف حسابك وكل ما يتبعه خلال 7 أيام: <a href="https://t.me/alhsaar4">تواصل مع المطوّر</a>.</p></div>
<p><a href="/privacy">سياسة الخصوصية</a></p>
<hr><div dir="ltr" style="text-align:left"><h2>Delete your account and data</h2><p>App: Sheikh Faisal Al-Hashidi (developer: Abu Abdulrahman Al-Athari).</p><p>In the app: More → My account → Delete account, then confirm. Your account number, your display name (if any), your e-mail address and sign-in (if you signed in with one), your likes and all your questions and their answers are deleted immediately and permanently. Nothing is retained.</p><p>If you cannot open the app, contact the developer at <a href="https://t.me/alhsaar4">t.me/alhsaar4</a> with your account number and the account and all its data will be deleted within 7 days.</p></div>`);

export async function invitePage(code, env, req) {
  code = code.replace(/[^0-9a-zA-Z-]/g, '').slice(0, 80);
  let info = null;
  try {
    const r = await env.HUB.get(env.HUB.idFromName('main')).fetch(new Request(new URL('/api/invite?code=' + code, req.url)));
    if (r.ok) info = await r.json();
  } catch {}
  if (!info) return shell('دعوة - ' + APP, `<h1>دعوة غير موجودة</h1><p>هذا الرابط غير صحيح، أو حُذفت دعوته. اطلب رابطًا جديدًا ممن أرسله إليك.</p>`);
  const who = info.role === 'sheikh' ? 'دعوة الشيخ' : info.role === 'dev' ? 'رمز المطوّر' : 'دعوة مشرف';
  if (info.used) return shell(who + ' - ' + APP, `<h1>${who}</h1><p>هذه الدعوة استُعملت من قبل، وكل دعوة لشخص واحد. اطلب دعوة جديدة ممن أرسلها إليك.</p>`);
  return shell(who + ' - ' + APP, `<h1>${who}</h1><p>تطبيق «${APP}»</p>
<div class="card"><h2>رمز الدعوة</h2><div class="code" id="c">${code}</div><button onclick="navigator.clipboard.writeText(document.getElementById('c').textContent).then(()=>{this.textContent='نُسخ الرمز'})">انسخ الرمز</button></div>
<div class="card"><h2>كيف تنضم</h2><ol><li>انسخ الرمز من هنا.</li><li>افتح التطبيق، ثم «المزيد»، ثم «حسابي».</li><li>اضغط «لديّ رمز دعوة» والصق الرمز.</li></ol><small>الدعوة لشخص واحد، وتنتهي بعد استعمالها.</small></div>`);
}
