"""A stand-in for Google's sign-in service, for testing on this machine only: it keeps users in memory,
answers the few calls the app and the service make, and 'confirms' an e-mail when /confirm?email= is opened."""
import json, sys, secrets
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs
U = {}   # email -> {password, verified, id}
T = {}   # token -> email ; refresh -> email
SENT = []
def tok(email):
    t = 'id.' + secrets.token_hex(12); r = 'rf.' + secrets.token_hex(12); T[t] = email; T[r] = email
    return {'idToken': t, 'refreshToken': r, 'expiresIn': '3600', 'email': email, 'localId': U[email]['id']}
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def out(self, code, o):
        b = json.dumps(o).encode(); self.send_response(code)
        for k, v in (('content-type', 'application/json'), ('access-control-allow-origin', '*'), ('access-control-allow-headers', '*'), ('content-length', str(len(b)))): self.send_header(k, v)
        self.end_headers(); self.wfile.write(b)
    def err(self, m): self.out(400, {'error': {'code': 400, 'message': m}})
    def do_OPTIONS(self): self.out(200, {})
    def do_GET(self):
        u = urlparse(self.path); q = parse_qs(u.query)
        if u.path == '/confirm':
            e = q.get('email', [''])[0].lower()
            if e in U: U[e]['verified'] = True
            return self.out(200, {'ok': e in U})
        if u.path == '/sent': return self.out(200, {'sent': SENT})
        self.out(404, {})
    def do_POST(self):
        u = urlparse(self.path); n = int(self.headers.get('content-length') or 0); raw = self.rfile.read(n).decode()
        if u.path == '/v1/token':
            f = parse_qs(raw); e = T.get(f.get('refresh_token', [''])[0])
            if not e or e not in U: return self.err('INVALID_REFRESH_TOKEN')
            t = tok(e); return self.out(200, {'id_token': t['idToken'], 'refresh_token': t['refreshToken'], 'expires_in': '3600'})
        b = json.loads(raw or '{}'); what = u.path.split(':')[-1]
        if what == 'signUp':
            e = (b.get('email') or '').strip().lower()
            if '@' not in e: return self.err('INVALID_EMAIL')
            if e in U: return self.err('EMAIL_EXISTS')
            if len(b.get('password') or '') < 6: return self.err('WEAK_PASSWORD : Password should be at least 6 characters')
            U[e] = {'password': b['password'], 'verified': False, 'id': secrets.token_hex(8)}; return self.out(200, tok(e))
        if what == 'signInWithPassword':
            e = (b.get('email') or '').strip().lower()
            if e not in U or U[e]['password'] != b.get('password'): return self.err('INVALID_LOGIN_CREDENTIALS')
            return self.out(200, tok(e))
        if what == 'sendOobCode':
            if b.get('requestType') == 'VERIFY_EMAIL':
                e = T.get(b.get('idToken'))
                if not e: return self.err('INVALID_ID_TOKEN')
                SENT.append(['verify', e]); return self.out(200, {'email': e})
            SENT.append(['reset', b.get('email')]); return self.out(200, {'email': b.get('email')})
        if what == 'lookup':
            e = T.get(b.get('idToken'))
            if not e or e not in U: return self.err('INVALID_ID_TOKEN')
            return self.out(200, {'users': [{'localId': U[e]['id'], 'email': e, 'emailVerified': U[e]['verified']}]})
        if what == 'delete':
            e = T.get(b.get('idToken'))
            if not e or e not in U: return self.err('USER_NOT_FOUND')
            del U[e]; return self.out(200, {})
        self.err('UNKNOWN')
ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1]) if len(sys.argv) > 1 else 8798), H).serve_forever()
