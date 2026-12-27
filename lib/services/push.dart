import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';
import 'store.dart';

/// The notices that reach the phone while the app is closed: a new book or a new printing, a new durra, the
/// answer for the one who asked, and a new question for the sheikh. The service sends them; the phone only
/// joins what concerns it, and leaves it when its owner turns it off.
class Push extends ChangeNotifier {
  Push._();
  static final Push I = Push._();

  bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  bool allowed = false, started = false;

  /// Opens what a notice speaks of (set by main.dart).
  void Function(String ref)? onOpen;

  Future<void> start() async {
    if (!supported || started) return;
    started = true;
    try {
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: 'AIzaSyCn1-ED-BdTmN6oOf80mrSGQU4KC8uXd_s',
          appId: ios ? kIosApp : '1:271769637628:android:7ac5870cab022ac85e3d79',
          messagingSenderId: '271769637628',
          projectId: 'alhashidi-app',
          storageBucket: 'alhashidi-app.firebasestorage.app',
          iosBundleId: 'com.abualathari.alhashidi',
        ),
      );
      final m = FirebaseMessaging.instance;
      await m.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      _heard((await m.getNotificationSettings()).authorizationStatus);
      FirebaseMessaging.onMessageOpenedApp.listen((r) => onOpen?.call('${r.data['open'] ?? ''}'));
      final first = await m.getInitialMessage();
      if (first != null) onOpen?.call('${first.data['open'] ?? ''}');
      m.onTokenRefresh.listen((_) {
        _in.clear();
        _sync();
      });
      Account.I.addListener(_sync);
      Store.I.addListener(_sync);
      await _sync();
    } catch (e) {
      debugPrint('push: $e');
    }
    notifyListeners();
  }

  void _heard(AuthorizationStatus s) {
    allowed = s == AuthorizationStatus.authorized || s == AuthorizationStatus.provisional;
  }

  /// Asked for at a moment the reader understands, not the instant the app opens.
  Future<bool> ask() async {
    if (!supported) return false;
    try {
      _heard((await FirebaseMessaging.instance.requestPermission()).authorizationStatus);
      if (allowed) unawaited(_sync());
    } catch (_) {}
    notifyListeners();
    return allowed;
  }

  final Set<String> _in = {};
  bool _busy = false, _again = false;
  String _last = '';

  Future<void> _sync() async {
    if (!allowed) return;
    final want = <String>{if (Store.I.noteBooks) 'books', if (Store.I.noteDurar) 'durar', ...Account.I.topics};
    final key = (want.toList()..sort()).join(' ');
    if (key == _last && _in.isNotEmpty) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final m = FirebaseMessaging.instance;
      final p = await SharedPreferences.getInstance();
      // on the iPhone nothing can be joined before Apple gives the phone its own address
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        var ready = false;
        for (var i = 0; i < 10 && !ready; i++) {
          ready = await m.getAPNSToken() != null;
          if (!ready) await Future<void>.delayed(const Duration(seconds: 2));
        }
        if (!ready) throw StateError('no address from Apple yet');
      }
      final was = {...(p.getStringList('push_in') ?? const <String>[]), ..._in};
      for (final t in was.difference(want)) {
        await m.unsubscribeFromTopic(t);
      }
      for (final t in want.difference(_in)) {
        await m.subscribeToTopic(t);
      }
      _in
        ..clear()
        ..addAll(want);
      _last = key;
      await p.setStringList('push_in', want.toList());
    } catch (e) {
      debugPrint('push topics: $e');
    }
    _busy = false;
    if (_again) {
      _again = false;
      unawaited(_sync());
    }
  }
}

/// The iPhone app's registration in the Firebase project.
const kIosApp = String.fromEnvironment('IOS_APP', defaultValue: '1:271769637628:ios:f84aea879ed34a585e3d79');
