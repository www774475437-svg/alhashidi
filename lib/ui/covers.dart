import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/shelf.dart';

/// The cover of a book the sheikh added: brought once and kept on the phone, so it shows with no network.
class NetCover extends StatefulWidget {
  final String url;
  final Widget orElse;
  const NetCover(this.url, {super.key, required this.orElse});
  @override
  State<NetCover> createState() => _NetCoverState();
}

class _NetCoverState extends State<NetCover> {
  static final Map<String, Future<File?>> _coming = {};
  File? _file;

  @override
  void initState() {
    super.initState();
    _get();
  }

  @override
  void didUpdateWidget(NetCover o) {
    super.didUpdateWidget(o);
    if (o.url != widget.url) {
      _file = null;
      _get();
    }
  }

  Future<void> _get() async {
    if (kIsWeb) return;
    final url = widget.url;
    final f = await (_coming[url] ??= _bring(url));
    if (f == null) _coming.remove(url); // tried again the next time it is shown
    if (mounted && url == widget.url && f != null) setState(() => _file = f);
  }

  static Future<File?> _bring(String url) async {
    final d = Shelf.I.place;
    if (d == null) return null;
    final f = File('${d.path}/${url.split('/').last}');
    try {
      if (await f.exists()) return f;
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
      if (r.statusCode != 200 || r.bodyBytes.length < 200) return null;
      await f.writeAsBytes(r.bodyBytes);
      return f;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return Image.network(widget.url, fit: BoxFit.cover, alignment: Alignment.topCenter, errorBuilder: (_, __, ___) => widget.orElse);
    final f = _file;
    return f == null ? widget.orElse : Image.file(f, fit: BoxFit.cover, alignment: Alignment.topCenter, errorBuilder: (_, __, ___) => widget.orElse);
  }
}
