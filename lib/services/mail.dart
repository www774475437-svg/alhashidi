import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';

/// The sign-in service's key for this app (a public value, as in every app that signs in this way).
const kFbKey = String.fromEnvironment('FB_KEY', defaultValue: 'AIzaSyCn1-ED-BdTmN6oOf80mrSGQU4KC8uXd_s');
const _idt = String.fromEnvironment('IDT', defaultValue: 'https://identitytoolkit.googleapis.com');
const _sts = String.fromEnvironment('STS', defaultValue: 'https://securetoken.googleapis.com');

/// Signing in with an e-mail and a password. The password goes from the phone to Google's sign-in service
/// and nowhere else; the app's own service only hears from Google whose e-mail it is, and ties it to the
/// reader's account, so the same account opens on another phone.
class Mail extends ChangeNotifier {
  Mail._();
  static final Mail I = Mail._();
  SharedPreferences? _p;

  String? email; // the e-mail this phone signed in with
  String? _refresh;
  String? _token;
  DateTime _until = DateTime.fromMillisecondsSinceEpoch(0);

  /// Signed in with an e-mail, whether it is confirmed yet or not.
  bool get signedIn => _refresh != null;

  /// Signed in, and the account in the app is tied to this e-mail.
  bool get linked => signedIn && Account.I.email != null;

  Future<void> load() async {
    try {
      _p = await SharedPreferences.getInstance();
      email = _p!.getString('mail_email');
      _refresh = _p!.getString('mail_refresh');
    } catch (_) {}
  }

  static String _why(String code) {
    if (code.startsWith('EMAIL_EXISTS')) return 'لهذا البريد حساب من قبل. اضغط «دخول»، أو «نسيت كلمة المرور».';
    if (code.startsWith('INVALID_LOGIN_CREDENTIALS') || code.startsWith('INVALID_PASSWORD') || code.startsWith('EMAIL_NOT_FOUND')) return 'البريد أو كلمة المرور غير صحيحة.';
    if (code.startsWith('WEAK_PASSWORD')) return 'كلمة المرور قصيرة: 6 أحرف على الأقل.';
    if (code.startsWith('INVALID_EMAIL') || code.startsWith('MISSING_EMAIL')) return 'اكتب البريد كاملًا وصحيحًا.';
    if (code.startsWith('MISSING_PASSWORD')) return 'اكتب كلمة المرور.';
    if (code.startsWith('TOO_MANY_ATTEMPTS')) return 'محاولات كثيرة. انتظر قليلًا ثم حاول.';
    if (code.startsWith('USER_DISABLED')) return 'هذا الحساب موقوف.';
    if (code.startsWith('TOKEN_EXPIRED') || code.startsWith('INVALID_ID_TOKEN') || code.startsWith('USER_NOT_FOUND') || code.startsWith('INVALID_REFRESH_TOKEN') || code.startsWith('CREDENTIAL_TOO_OLD')) {
      return 'انتهت جلسة الدخول. سجّل الدخول من جديد.';
    }
    return 'تعذّر تنفيذ الطلب. حاول بعد قليل.';
  }

  /// One request to the sign-in service: what it answered, or a sentence that says why not.
  Future<(Map<String, dynamic>?, String?)> _post(String what, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(Uri.parse('$_idt/v1/accounts:$what?key=$kFbKey'), headers: {'content-type': 'application/json', 'x-firebase-locale': 'ar'}, body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));
      Map<String, dynamic> d = {};
      try {
        d = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {}
      if (res.statusCode >= 300) return (null, _why('${(d['error'] as Map?)?['message'] ?? ''}'));
      return (d, null);
    } catch (_) {
      return (null, 'تعذّر الاتصال. تحقق من الشبكة ثم حاول.');
    }
  }

  Future<void> _keep(Map<String, dynamic> d, String mail) async {
    email = mail.trim().toLowerCase();
    _refresh = '${d['refreshToken']}';
    _token = '${d['idToken']}';
    _until = DateTime.now().add(Duration(seconds: (int.tryParse('${d['expiresIn']}') ?? 3600) - 120));
    await _p?.setString('mail_email', email!);
    await _p?.setString('mail_refresh', _refresh!);
    notifyListeners();
  }

  Future<void> _drop() async {
    email = null;
    _refresh = null;
    _token = null;
    await _p?.remove('mail_email');
    await _p?.remove('mail_refresh');
    notifyListeners();
  }

  /// A new account: the confirming message goes to the e-mail at once.
  Future<String?> signUp(String mail, String pass) async {
    final (d, e) = await _post('signUp', {'email': mail.trim(), 'password': pass, 'returnSecureToken': true});
    if (d == null) return e;
    await _keep(d, mail);
    return sendConfirm();
  }

  Future<String?> signIn(String mail, String pass) async {
    final (d, e) = await _post('signInWithPassword', {'email': mail.trim(), 'password': pass, 'returnSecureToken': true});
    if (d == null) return e;
    await _keep(d, mail);
    return null;
  }

  /// A fresh token, which carries whether the e-mail was confirmed since the last one.
  Future<(String?, String?)> _fresh({bool force = false}) async {
    if (_refresh == null) return (null, 'سجّل الدخول أولًا.');
    if (!force && _token != null && DateTime.now().isBefore(_until)) return (_token, null);
    try {
      final res = await http
          .post(Uri.parse('$_sts/v1/token?key=$kFbKey'), headers: {'content-type': 'application/x-www-form-urlencoded'}, body: 'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(_refresh!)}')
          .timeout(const Duration(seconds: 20));
      Map<String, dynamic> d = {};
      try {
        d = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {}
      if (res.statusCode >= 300) {
        final why = _why('${(d['error'] as Map?)?['message'] ?? ''}');
        if (why.startsWith('انتهت')) await _drop();
        return (null, why);
      }
      _token = '${d['id_token']}';
      _refresh = '${d['refresh_token'] ?? _refresh}';
      _until = DateTime.now().add(Duration(seconds: (int.tryParse('${d['expires_in']}') ?? 3600) - 120));
      await _p?.setString('mail_refresh', _refresh!);
      return (_token, null);
    } catch (_) {
      return (null, 'تعذّر الاتصال. تحقق من الشبكة ثم حاول.');
    }
  }

  Future<String?> sendConfirm() async {
    final (t, e) = await _fresh();
    if (t == null) return e;
    final (_, e2) = await _post('sendOobCode', {'requestType': 'VERIFY_EMAIL', 'idToken': t});
    return e2;
  }

  Future<String?> sendReset(String mail) async {
    final (_, e) = await _post('sendOobCode', {'requestType': 'PASSWORD_RESET', 'email': mail.trim()});
    return e;
  }

  /// Ties the account in the app to the e-mail. Returns (done, why not): done is false with no reason
  /// when the only thing missing is the reader pressing the link in the confirming message.
  Future<(bool, String?)> link() async {
    final (t, e) = await _fresh(force: true);
    if (t == null) return (false, e);
    final r = await Account.I.tieMail(t);
    if (r == null) {
      notifyListeners();
      return (true, null);
    }
    return (false, r.isEmpty ? null : r);
  }

  /// This phone leaves the account. The account stays, and opens again by signing in.
  Future<String?> signOut() async {
    final e = await Account.I.leaveMail();
    if (e != null) return e;
    await _drop();
    return null;
  }

  /// Before the account is deleted for good: the sign-in itself is deleted from the sign-in service.
  Future<String?> deleteSignIn() async {
    if (!signedIn) return null;
    final (t, e) = await _fresh(force: true);
    if (t != null) {
      final (_, e2) = await _post('delete', {'idToken': t});
      if (e2 != null && !e2.startsWith('انتهت')) return e2;
    } else if (e != null && !e.startsWith('انتهت')) {
      return e;
    }
    await _drop();
    return null;
  }
}
