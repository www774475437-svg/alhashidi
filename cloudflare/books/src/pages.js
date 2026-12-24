// The few pages a browser opens: the app's own page, its privacy page, and the page of an invitation.
const APP = 'الشيخ فيصل الحاشدي';
const shell = (title, body) => new Response(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${title}</title><style>
body{margin:0;font-family:-apple-system,"Segoe UI",Tahoma,sans-serif;background:#f6f1e8;color:#2a1d12;line-height:1.9}
main{max-width:620px;margin:0 auto;padding:28px 20px 60px}h1{font-size:26px;margin:8px 0 4px;color:#7c3f30}h2{font-size:18px;margin:22px 0 4px}
.card{background:#fff;border-radius:22px;padding:18px 20px;margin:14px 0;box-shadow:0 2px 14px rgba(60,30,10,.07)}
.code{direction:ltr;font:600 20px ui-monospace,Menlo,monospace;background:#f3ebdd;border-radius:14px;padding:12px;text-align:center;word-break:break-all;user-select:all}
button{font:inherit;font-weight:700;border:0;border-radius:26px;padding:12px 22px;color:#fff;background:linear-gradient(225deg,#8b5a27,#7c3f30);width:100%;margin-top:12px}
small{color:#8a7a68}ol{padding-inline-start:22px;margin:6px 0}@media(prefers-color-scheme:dark){body{background:#000;color:#f2ece2}.card{background:#1c1c1e}.code{background:#2a2622}h1{color:#e2a692}}
</style></head><body><main>${body}</main></body></html>`, { headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' } });

export const homePage = () => shell(APP, `<h1>${APP}</h1><p>كتب الشيخ فيصل بن عبده قائد الحاشدي، وترجمته، ودرره ومقالاته، في تطبيق واحد.</p>
<div class="card"><h2>في التطبيق</h2><ol><li>كتب الشيخ بأغلفتها، تُقرأ داخل التطبيق وبلا إنترنت بعد تنزيلها.</li><li>ترجمة الشيخ مصوّرة ومكتوبة.</li><li>درر الشيخ ومنتقياته ومقالاته.</li><li>«اسأل الشيخ».</li></ol></div>
<p><a href="/privacy">سياسة الخصوصية</a> · <a href="https://t.me/alhsaar4">تواصل مع المطوّر</a></p>`);

export const privacyPage = () => shell('سياسة الخصوصية - ' + APP, `<h1>سياسة الخصوصية</h1><small>تطبيق «${APP}»</small>
<div class="card"><h2>القراءة بلا حساب</h2><p>تصفح الكتب والترجمة والدرر والمقالات لا يحتاج حسابًا، ولا يُجمع فيه شيء عنك. محفوظاتك وعلاماتك وموضع توقفك واختيارك للمظهر تبقى في جوالك.</p></div>
<div class="card"><h2>«اسأل الشيخ»</h2><p>إذا أرسلت سؤالًا يُنشأ لك حساب في التطبيق: رقم حساب، ومفتاح يبقى في جوالك، والاسم الذي تكتبه إن كتبت اسمًا. لا نطلب رقم هاتف، والبريد اختياري.</p>
<p>يُحفظ نص سؤالك وجوابه في خادم التطبيق. لا يقرأ الأسئلة إلا الشيخ ومن يأذن له من مشرفيه.</p></div>
<div class="card"><h2>الدخول بالبريد (اختياري)</h2><p>إن سجّلت الدخول ببريدك الإلكتروني حُفظ بريدك مع حسابك، ليعود حسابك كما هو إذا غيّرت جوالك، وليُعرف به الشيخ ومشرفوه. الدخول يتم عبر خدمة Firebase Authentication من Google: كلمة المرور تُحفظ عندها مشفّرة ولا تصل إلى خادم التطبيق. لا نرسل إلى بريدك إلا رسالة التفعيل، ورسالة تغيير كلمة المرور إذا طلبتها.</p></div>
<div class="card"><h2>حذف حسابك</h2><p>من «المزيد» ثم «حسابي» ثم «حذف الحساب»: يُحذف حسابك وبريدك وأسئلتك وأجوبتها نهائيًا. <a href="/delete">تفاصيل الحذف</a>.</p></div>
<div class="card"><h2>ما لا نفعله</h2><p>لا إعلانات، ولا تتبّع، ولا بيع للمعلومات، ولا مشاركة لها مع أحد.</p></div>
<div class="card"><h2>الشبكة</h2><p>تُستعمل الشبكة لإحضار الكتاب الذي تفتحه إلى جوالك، ولإرسال الأسئلة واستقبال أجوبتها.</p></div>
<p>لأي سؤال عن الخصوصية: <a href="https://t.me/alhsaar4">تواصل مع المطوّر</a>.</p>
<hr><div dir="ltr" style="text-align:left"><h2>Privacy Policy (English summary)</h2><p>Reading books, the biography and articles needs no account and collects nothing. If you send a question through “Ask the Sheikh”, the app creates an account (an account number and a key stored on your device, plus a display name if you type one) and stores your question and its answer on our server. Signing in with an e-mail address and password is optional: it is handled by Google's Firebase Authentication (the password never reaches our server), and your e-mail address is stored with your account so the account can be restored on another phone and so the sheikh and his helpers are recognised. We send only the confirmation e-mail and, on request, the password-reset e-mail. We ask for no phone number. Questions are read only by the sheikh and the helpers he allows. You can delete your account, your e-mail address and all your questions at any time from More → My account → Delete account. No ads, no tracking, no data sharing.</p></div>`);

export const deletePage = () => shell('حذف الحساب - ' + APP, `<h1>حذف الحساب وبياناته</h1><small>تطبيق «${APP}»</small>
<div class="card"><h2>من داخل التطبيق</h2><ol><li>افتح التطبيق ثم «المزيد».</li><li>اختر «حسابي».</li><li>اضغط «حذف الحساب» ثم أكّد.</li></ol><p>يُحذف فورًا ونهائيًا: رقم حسابك، واسمك إن كتبته، وبريدك الإلكتروني وتسجيل دخولك إن كنت سجّلت به، وكل أسئلتك وأجوبتها. لا يبقى منها شيء في الخادم.</p></div>
<div class="card"><h2>إن لم تستطع فتح التطبيق</h2><p>راسل المطوّر واذكر رقم حسابك، فيُحذف حسابك وكل ما يتبعه خلال 7 أيام: <a href="https://t.me/alhsaar4">تواصل مع المطوّر</a>.</p></div>
<p><a href="/privacy">سياسة الخصوصية</a></p>
<hr><div dir="ltr" style="text-align:left"><h2>Delete your account and data</h2><p>App: Sheikh Faisal Al-Hashidi (developer: Abu Abdulrahman Al-Athari).</p><p>In the app: More → My account → Delete account, then confirm. Your account number, your display name (if any), your e-mail address and sign-in (if you signed in with one) and all your questions and their answers are deleted immediately and permanently. Nothing is retained.</p><p>If you cannot open the app, contact the developer at <a href="https://t.me/alhsaar4">t.me/alhsaar4</a> with your account number and the account and all its data will be deleted within 7 days.</p></div>`);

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
