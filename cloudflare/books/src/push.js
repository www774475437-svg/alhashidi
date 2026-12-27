// The notices that reach the phones (Firebase Cloud Messaging). They work once the service's key is put in
// the secret FCM_SA; before that nothing is sent, and «الجديد» inside the app still shows everything.
const b64 = (b) => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const txt = (s) => new TextEncoder().encode(s);
let TOKEN = null, UNTIL = 0;

async function access(sa, url) {
  if (TOKEN && Date.now() < UNTIL) return TOKEN;
  const now = Math.floor(Date.now() / 1000);
  const head = b64(txt(JSON.stringify({ alg: 'RS256', typ: 'JWT' })));
  const body = b64(txt(JSON.stringify({ iss: sa.client_email, aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600, scope: 'https://www.googleapis.com/auth/firebase.messaging' })));
  const der = Uint8Array.from(atob(sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '')), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = b64(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, txt(`${head}.${body}`)));
  const r = await fetch(url, { method: 'POST', headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${head}.${body}.${sig}` }) });
  const j = await r.json();
  if (!j.access_token) throw new Error(`token: ${j.error || r.status}`);
  TOKEN = j.access_token;
  UNTIL = Date.now() + 50 * 60000;
  return TOKEN;
}

export async function push(env, topic, title, body, open) {
  if (!env.FCM_SA || !topic) return false;
  const sa = JSON.parse(env.FCM_SA);
  const base = env.FCM || 'https://fcm.googleapis.com';
  const token = await access(sa, env.OAUTH || 'https://oauth2.googleapis.com/token');
  const r = await fetch(`${base}/v1/projects/${sa.project_id}/messages:send`, {
    method: 'POST', headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ message: { topic, notification: { title, body }, data: { open: open || '' },
      android: { priority: 'HIGH', notification: { channel_id: 'news', sound: 'default' } },
      apns: { headers: { 'apns-priority': '10' }, payload: { aps: { sound: 'default' } } } } }) });
  if (!r.ok) throw new Error(`fcm ${r.status} ${(await r.text()).slice(0, 160)}`);
  return true;
}
