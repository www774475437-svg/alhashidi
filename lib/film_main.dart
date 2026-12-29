// The app itself, unchanged, opened with an ear for the one who films it: he asks where a word stands on
// the screen, touches it from outside like a finger, and types into the open field.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter_driver/driver_extension.dart';

import 'main.dart' as app;

RenderBox? _box(Element e) {
  final r = e.renderObject;
  return r is RenderBox && r.attached && r.hasSize ? r : null;
}

List<Map<String, dynamic>> _find(String t, bool part) {
  final v = WidgetsBinding.instance.platformDispatcher.views.first;
  final size = v.physicalSize / v.devicePixelRatio;
  final out = <Map<String, dynamic>>[];
  void walk(Element e) {
    final w = e.widget;
    String? s;
    if (w is Text) s = w.data ?? w.textSpan?.toPlainText();
    if (w is Tooltip) s = w.message;
    if (w is TextField) s = w.decoration?.hintText;
    if (w is Switch) s = '<switch>';
    if (s != null && (part ? s.contains(t) : s.trim() == t)) {
      final b = _box(e);
      if (b != null) {
        final c = b.localToGlobal(b.size.center(Offset.zero));
        var hit = false;
        if (c.dx > 0 && c.dy > 0 && c.dx < size.width && c.dy < size.height) {
          final r = HitTestResult();
          WidgetsBinding.instance.hitTestInView(r, c, v.viewId);
          for (final p in r.path) {
            Object? n = p.target;
            while (n is RenderObject) {
              if (n == b) {
                hit = true;
                break;
              }
              n = n.parent;
            }
            if (hit) break;
          }
        }
        out.add({'x': c.dx * v.devicePixelRatio, 'y': c.dy * v.devicePixelRatio, 'hit': hit, 'w': b.size.width * v.devicePixelRatio, 'h': b.size.height * v.devicePixelRatio});
      }
    }
    e.visitChildElements(walk);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(walk);
  return out;
}

EditableTextState? _field() {
  final c = FocusManager.instance.primaryFocus?.context;
  if (c == null) return null;
  EditableTextState? s;
  if (c is StatefulElement && c.state is EditableTextState) s = c.state as EditableTextState;
  s ??= c.findAncestorStateOfType<EditableTextState>();
  if (s == null) {
    void walk(Element e) {
      if (e is StatefulElement && e.state is EditableTextState) s ??= e.state as EditableTextState;
      if (s == null) e.visitChildElements(walk);
    }

    (c as Element).visitChildElements(walk);
  }
  return s;
}

/// Where the first and the last letter of some words stand, in a text that is open on the screen.
Map<String, dynamic>? _words(String from, String to) {
  final d = WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
  Map<String, dynamic>? out;
  void walk(Element e) {
    if (e is StatefulElement && e.state is EditableTextState) {
      final s = e.state as EditableTextState;
      final t = s.textEditingValue.text;
      final a = t.indexOf(from), z = a < 0 ? -1 : t.indexOf(to, a);
      if (a >= 0 && z >= 0) {
        final r = s.renderEditable;
        Offset at(int i) {
          final c = r.getLocalRectForCaret(TextPosition(offset: i));
          return r.localToGlobal(c.center);
        }

        final p = at(a + 1), q = at(z + to.length);
        out = {'x1': p.dx * d, 'y1': p.dy * d, 'x2': q.dx * d, 'y2': q.dy * d, 'sel': s.textEditingValue.selection.isValid ? s.textEditingValue.selection.textInside(t) : ''};
      }
    }
    e.visitChildElements(walk);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(walk);
  return out;
}

Future<String> _ear(String? m) async {
  final q = jsonDecode(m!) as Map<String, dynamic>;
  switch (q['do']) {
    case 'find':
      return jsonEncode(_find(q['t'] as String, q['part'] == true));
    case 'type':
      final s = _field();
      if (s == null) return 'null';
      final t = q['t'] as String;
      s.userUpdateTextEditingValue(TextEditingValue(text: t, selection: TextSelection.collapsed(offset: (q['at'] as int?) ?? t.length)), SelectionChangedCause.keyboard);
      return jsonEncode(true);
    case 'read':
      return jsonEncode(_field()?.textEditingValue.text);
    case 'words':
      return jsonEncode(_words(q['a'] as String, q['z'] as String));
    case 'all': // every word on the screen, to know where he stands if something is missed
      final out = <String>{};
      void walk(Element e) {
        final w = e.widget;
        if (w is Text) out.add('${w.data ?? w.textSpan?.toPlainText()}');
        e.visitChildElements(walk);
      }
      WidgetsBinding.instance.rootElement?.visitChildElements(walk);
      return jsonEncode(out.toList());
  }
  return 'null';
}

/// The pretend phone draws slowly, so everything is made this many times slower while filming, and the film is
/// then played that much faster: it comes out at the app's own pace, and smooth.
const kSlow = int.fromEnvironment('SLOW', defaultValue: 1);

void main() => runZoned(
      () {
        enableFlutterDriverExtension(handler: _ear, enableTextEntryEmulation: false);
        timeDilation = kSlow.toDouble();
        app.main();
      },
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, d, f) => parent.createTimer(zone, d * kSlow, f),
      ),
    );
