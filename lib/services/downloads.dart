import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog.dart';

/// The recordings he keeps on the phone to hear with no network. They come one after another,
/// so a whole book can be asked for at once.
class Downloads extends ChangeNotifier {
  Downloads._();
  static final Downloads I = Downloads._();

  final Map<String, Map<String, dynamic>> items = {}; // recording key → {b, c, t, size, file, at}
  final Map<String, double> busy = {}; // the one that is coming: how much has come, 0..1 (-1 unknown)
  final List<(Book, Chapter)> waiting = []; // asked for, not begun yet
  final Set<String> _stop = {};
  String _dir = '';
  SharedPreferences? _p;
  bool _running = false;
  String? lastProblem;
  bool get can => !kIsWeb;

  Future<void> load() async {
    if (kIsWeb) return;
    try {
      _p = await SharedPreferences.getInstance();
      final d = Directory('${(await getApplicationSupportDirectory()).path}/audio');
      if (!d.existsSync()) d.createSync(recursive: true);
      _dir = d.path;
      (jsonDecode(_p!.getString('downloads') ?? '{}') as Map<String, dynamic>).forEach((k, v) {
        final m = Map<String, dynamic>.from(v as Map);
        if (File('$_dir/${m['file']}').existsSync()) items[k] = m;
      });
      // what was left half-way by a closed app
      for (final f in d.listSync()) {
        if (f.path.endsWith('.part')) {
          try {
            f.deleteSync();
          } catch (_) {}
        }
      }
    } catch (_) {}
    notifyListeners();
  }

  void _keep() {
    _p?.setString('downloads', jsonEncode(items));
    notifyListeners();
  }

  bool has(String key) => items.containsKey(key);
  bool queued(String key) => busy.containsKey(key) || waiting.any((w) => w.$2.key == key);

  /// The file of the recording on the phone, when it is there.
  String? pathOf(String key) {
    final m = items[key];
    if (m == null || _dir.isEmpty) return null;
    final f = '$_dir/${m['file']}';
    return File(f).existsSync() ? f : null;
  }

  int get bytes => items.values.fold(0, (a, m) => a + ((m['size'] as num?)?.toInt() ?? 0));
  int countOf(String book) => items.values.where((m) => m['b'] == book).length;
  int bytesOf(String book) => items.values.where((m) => m['b'] == book).fold(0, (a, m) => a + ((m['size'] as num?)?.toInt() ?? 0));

  static String size(int b) {
    if (b >= 1024 * 1024 * 1024) return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(1)} جيجا';
    if (b >= 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(b >= 100 * 1024 * 1024 ? 0 : 1)} ميجا';
    return '${(b / 1024).ceil()} كيلو';
  }

  /// Asks for these recordings; the ones already kept or already asked for are passed over.
  /// Returns how many were added to the line.
  int ask(Book b, Iterable<Chapter> list) {
    if (kIsWeb || _dir.isEmpty) return 0;
    var n = 0;
    for (final c in list) {
      if (has(c.key) || queued(c.key)) continue;
      waiting.add((b, c));
      n++;
    }
    notifyListeners();
    _run();
    return n;
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    try {
      while (waiting.isNotEmpty) {
        final (b, c) = waiting.removeAt(0);
        final why = await _fetch(b, c);
        if (why != null && why.isNotEmpty) {
          lastProblem = why;
          // the network went: what waits is let go, he asks again when it is back
          waiting.clear();
          notifyListeners();
        }
      }
    } finally {
      _running = false;
    }
  }

  Future<String?> _fetch(Book b, Chapter c) async {
    busy[c.key] = 0;
    _stop.remove(c.key);
    notifyListeners();
    final safe = c.key.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final part = File('$_dir/$safe.part');
    final client = http.Client();
    IOSink? out;
    try {
      final r = await client.send(http.Request('GET', Uri.parse(b.urlOf(c)))).timeout(const Duration(seconds: 45));
      if (r.statusCode != 200) return 'تعذّر تنزيل المقطع الآن. جرّب بعد قليل.';
      final total = r.contentLength ?? c.size;
      out = part.openWrite();
      var got = 0, shown = 0.0;
      await for (final chunk in r.stream.timeout(const Duration(seconds: 60))) {
        if (_stop.contains(c.key)) throw const _Stopped();
        out.add(chunk);
        got += chunk.length;
        final now = total > 0 ? got / total : -1.0;
        if (total <= 0 || now - shown >= 0.02) {
          shown = now;
          busy[c.key] = now.clamp(-1.0, 1.0);
          notifyListeners();
        }
      }
      await out.flush();
      await out.close();
      out = null;
      if (got < 1024) return 'تعذّر تنزيل المقطع الآن. جرّب بعد قليل.';
      final dot = c.file.lastIndexOf('.');
      final ext = dot > 0 && c.file.length - dot <= 5 ? c.file.substring(dot + 1).toLowerCase() : 'mp3';
      final name = '$safe.$ext';
      await part.rename('$_dir/$name');
      items[c.key] = {'b': b.id, 'c': c.i, 't': c.name, 'size': got, 'file': name, 'at': DateTime.now().millisecondsSinceEpoch};
      _keep();
      return null;
    } on _Stopped {
      return '';
    } catch (_) {
      return 'انقطع التنزيل. تأكد من اتصال الشبكة.';
    } finally {
      try {
        await out?.close();
      } catch (_) {}
      client.close();
      busy.remove(c.key);
      _stop.remove(c.key);
      if (part.existsSync()) {
        try {
          part.deleteSync();
        } catch (_) {}
      }
      notifyListeners();
    }
  }

  void cancel(String key) {
    waiting.removeWhere((w) => w.$2.key == key);
    if (busy.containsKey(key)) _stop.add(key);
    notifyListeners();
  }

  /// Stops what is coming of this book and lets go what waits of it.
  void cancelBook(String book) {
    waiting.removeWhere((w) => w.$1.id == book);
    for (final k in busy.keys) {
      if (k.startsWith('$book/')) _stop.add(k);
    }
    notifyListeners();
  }

  bool busyWith(String book) => busy.keys.any((k) => k.startsWith('$book/')) || waiting.any((w) => w.$1.id == book);
  int waitingOf(String book) => waiting.where((w) => w.$1.id == book).length + busy.keys.where((k) => k.startsWith('$book/')).length;

  void remove(String key) {
    final m = items.remove(key);
    if (m != null) {
      try {
        File('$_dir/${m['file']}').deleteSync();
      } catch (_) {}
    }
    _keep();
  }

  void removeBook(String book) {
    for (final k in items.keys.where((k) => items[k]!['b'] == book).toList()) {
      final m = items.remove(k);
      try {
        File('$_dir/${m!['file']}').deleteSync();
      } catch (_) {}
    }
    _keep();
  }

  void removeAll() {
    for (final k in items.keys.toList()) {
      final m = items.remove(k);
      try {
        File('$_dir/${m!['file']}').deleteSync();
      } catch (_) {}
    }
    _keep();
  }
}

class _Stopped implements Exception {
  const _Stopped();
}
