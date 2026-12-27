import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Where the app's own service lives: the store of the books, the accounts and «اسأل الشيخ».
const kApi = String.fromEnvironment('API', defaultValue: 'https://alhashidi-books.www774475437.workers.dev');

/// What comes back from the service: the answer, or a sentence that says why not.
class Reply {
  final Map<String, dynamic>? data;
  final String? error;
  const Reply(this.data, this.error);
  bool get ok => error == null;
  List<Map<String, dynamic>> list([String k = 'list']) => [for (final x in (data?[k] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
}

/// The reader's account: a key made for this phone and kept on it, and a number the reader can give to
/// whoever adds him. It is made only when it is first needed. Whoever wishes ties it to his e-mail (see
/// Mail), and then the same account opens on another phone.
class Account extends ChangeNotifier {
  Account._();
  static final Account I = Account._();
  SharedPreferences? _p;

  String? _key;
  int id = 0;
  String name = '';
  String role = ''; // '' a reader, 'mod' a supervisor, 'sheikh', 'dev'
  String? email; // the e-mail the account is tied to, when its owner signed in
  List<String> perms = [];
  bool askOpen = false; // whether «اسأل الشيخ» takes questions
  int? defTone; // the colour the sheikh chose for everyone who has not chosen his own
  int answers = 0; // answers the reader has not seen yet
  int inbox = 0; // questions waiting for the sheikh
  int limit = 5; // questions one may send in a day
  String word = ''; // the sheikh's word to those who ask
  String site = ''; // the sheikh's own address, once it is his
  List<String> topics = []; // where this account's notices come

  /// What each answer of the service also tells of the likes (Live listens).
  void Function(Map<String, dynamic> d)? onLikes;

  bool get has => _key != null;
  String? get key => _key;
  bool get isDev => role == 'dev';
  bool get isSheikh => role == 'sheikh';
  bool get isBoss => isDev || isSheikh;
  bool get isStaff => role.isNotEmpty;
  bool can(String what) => isBoss || (role == 'mod' && perms.contains(what));
  bool get canAnswer => isSheikh || (role == 'mod' && perms.contains('ask'));

  /// «اسأل الشيخ» has a place in the bar when it is open, and always for those who run it.
  bool get askShown => askOpen || isBoss || canAnswer;
  String get roleName => switch (role) { 'dev' => 'المطوّر', 'sheikh' => 'الشيخ', 'mod' => 'مشرف', _ => 'قارئ' };

  Future<void> load() async {
    try {
      _p = await SharedPreferences.getInstance();
      _key = _p!.getString('acct_key');
      final m = _p!.getString('acct_me');
      if (m != null) _take(jsonDecode(m) as Map<String, dynamic>, save: false);
    } catch (_) {}
    unawaited(refresh());
  }

  void _take(Map<String, dynamic> d, {bool save = true}) {
    final me = d['me'] as Map?;
    if (me != null) {
      id = (me['id'] as num?)?.toInt() ?? id;
      name = '${me['name'] ?? ''}';
      role = '${me['role'] ?? ''}';
      perms = [for (final x in (me['perms'] as List? ?? const [])) '$x'];
      email = me['email'] == null ? null : '${me['email']}';
    }
    final c = d['config'] as Map?;
    if (c != null) {
      askOpen = c['ask'] == true;
      defTone = (c['tone'] as num?)?.toInt();
      limit = (c['limit'] as num?)?.toInt() ?? 5;
      word = '${c['word'] ?? ''}';
      site = '${c['site'] ?? ''}';
    }
    final n = d['counts'] as Map?;
    if (n != null) {
      answers = (n['answers'] as num?)?.toInt() ?? 0;
      inbox = (n['inbox'] as num?)?.toInt() ?? 0;
    }
    if (d['topics'] is List) topics = [for (final x in d['topics'] as List) '$x'];
    if (d['likes'] != null || d['mine'] != null) onLikes?.call(d);
    if (save) {
      _p?.setString('acct_me', jsonEncode({
        'me': {'id': id, 'name': name, 'role': role, 'perms': perms, 'email': email},
        'config': {'ask': askOpen, 'tone': defTone, 'limit': limit, 'word': word, 'site': site},
      }));
    }
    notifyListeners();
  }

  /// One request to the service. The words of a refusal come from the service itself, in Arabic.
  Future<Reply> call(String method, String path, [Map<String, dynamic>? body]) async {
    try {
      final req = http.Request(method, Uri.parse(path.startsWith('~') ? '$kApi${path.substring(1)}' : '$kApi/api$path'));
      if (_key != null) req.headers['x-key'] = _key!;
      if (body != null) {
        req.headers['content-type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 20)));
      Map<String, dynamic> d = {};
      try {
        d = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {}
      if (res.statusCode == 401 && _key != null && path != '/hello') {
        // the account was deleted from another place: this phone forgets it
        await _forget();
      }
      if (res.statusCode >= 300) return Reply(null, '${d['error'] ?? 'تعذّر تنفيذ الطلب.'}');
      return Reply(d, null);
    } catch (_) {
      return const Reply(null, 'تعذّر الاتصال. تحقق من الشبكة ثم حاول.');
    }
  }

  Future<void> _forget() async {
    _key = null;
    id = 0;
    name = '';
    role = '';
    perms = [];
    email = null;
    answers = 0;
    inbox = 0;
    topics = [];
    onLikes?.call({'mine': []});
    await _p?.remove('acct_key');
    await _p?.remove('acct_me');
    notifyListeners();
  }

  /// What changed since the app was last opened: the reader's place, the settings, the counts.
  Future<void> refresh() async {
    final r = await call('GET', has ? '/me' : '/config');
    if (r.ok) _take(r.data!);
  }

  /// Makes the account if this phone has none yet. Returns why it could not, or null.
  Future<String?> ensure({String? name}) async {
    if (has) return null;
    final r = await call('POST', '/hello', {if (name != null) 'name': name});
    if (!r.ok) return r.error;
    _key = '${r.data!['key']}';
    await _p?.setString('acct_key', _key!);
    _take(r.data!);
    return null;
  }

  Future<String?> rename(String n) async {
    final e = await ensure(name: n);
    if (e != null) return e;
    final r = await call('PUT', '/me', {'name': n});
    if (r.ok) _take(r.data!);
    return r.error;
  }

  /// An invitation's code, or the whole link it came in.
  Future<String?> join(String code) async {
    final e = await ensure();
    if (e != null) return e;
    final r = await call('POST', '/join', {'code': code.trim()});
    if (r.ok) {
      _take(r.data!);
      unawaited(refresh());
    }
    return r.error;
  }

  /// Ties the account to the e-mail the token proves. Null when done; an empty sentence when the e-mail
  /// only waits for its owner to confirm it; otherwise why not.
  Future<String?> tieMail(String token) async {
    final e = await ensure();
    if (e != null) return e;
    final r = await call('POST', '/mail', {'idToken': token});
    if (!r.ok) return r.error;
    if (r.data!['verified'] != true) return '';
    _take(r.data!);
    return null;
  }

  /// This phone leaves the account it signed in to, and starts as a reader's phone again.
  Future<String?> leaveMail() async {
    if (!has) return null;
    final r = await call('POST', '/mail/out');
    if (!r.ok && has) return r.error;
    if (r.ok && r.data!['left'] != true) {
      // the account had no e-mail tied to it: it stays this phone's own
      return null;
    }
    await _forget();
    unawaited(refresh());
    return null;
  }

  Future<String?> deleteForever() async {
    if (!has) return null;
    final r = await call('DELETE', '/me');
    if (!r.ok) return r.error;
    await _forget();
    unawaited(refresh());
    return null;
  }

  Future<String?> setConfig(Map<String, dynamic> c) async {
    final r = await call('PUT', '/config', c);
    if (r.ok) _take(r.data!);
    return r.error;
  }

  Future<String?> ask(String text, String name, {String ch = '', String about = ''}) async {
    final e = await ensure(name: name);
    if (e != null) return e;
    final r = await call('POST', '/q', {'text': text, 'name': name, 'ch': ch, 'about': about});
    if (r.ok) this.name = name;
    return r.error;
  }

  void sawAnswers() {
    if (answers == 0) return;
    answers = 0;
    notifyListeners();
  }

  void setInbox(int n) {
    if (inbox == n) return;
    inbox = n;
    notifyListeners();
  }
}

/// The time of a question or an answer, said the way people say it.
String whenOf(int ms) {
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inMinutes < 1) return 'الآن';
  if (d.inMinutes < 60) return 'قبل ${d.inMinutes} د';
  if (d.inHours < 24) return 'قبل ${d.inHours} س';
  if (d.inDays < 30) return d.inDays == 1 ? 'أمس' : 'قبل ${d.inDays} يومًا';
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${t.year}/${t.month}/${t.day}';
}
