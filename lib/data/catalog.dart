import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Where the list of books is kept outside the app, so a book can be added or the place of its
/// sound changed without a new version. Small text files only; the sound itself is never there.
const kRemote = 'https://raw.githubusercontent.com/www774475437-svg/masmou3/main/catalog';

/// Arabic letters brought to one shape, so a search finds a word however it was written.
String norm(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || r == 0x0640) continue;
    if (r == 0x0623 || r == 0x0625 || r == 0x0622 || r == 0x0671) {
      b.writeCharCode(0x0627);
    } else if (r == 0x0649) {
      b.writeCharCode(0x064A);
    } else if (r == 0x0629) {
      b.writeCharCode(0x0647);
    } else if (r == 0x0624) {
      b.writeCharCode(0x0648);
    } else if (r == 0x0626) {
      b.writeCharCode(0x064A);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// One recording of a book: a lesson, a chapter, a tape.
class Chapter {
  final String book;
  final int i;
  final String title, file;
  final int secs, size;
  const Chapter(this.book, this.i, this.title, this.file, this.secs, this.size);
  String get key => '$book/$i';
  String get name => title.isEmpty ? 'المقطع ${i + 1}' : title;
}

/// A book that is listened to: an explanation by a sheikh, or a book read aloud.
class Book {
  final String id, title, who, cat, base, about, matn;
  final int n, secs, bytes, rank;
  late final String key = norm('$title $who $cat $matn');
  List<Chapter>? chapters;
  Book.from(Map<String, dynamic> m)
      : id = '${m['id']}',
        title = '${m['t'] ?? ''}',
        who = '${m['a'] ?? ''}',
        cat = '${m['c'] ?? 'متفرقات'}',
        base = '${m['u'] ?? ''}',
        about = '${m['i'] ?? ''}',
        matn = '${m['o'] ?? ''}',
        n = (m['n'] as num?)?.toInt() ?? 0,
        secs = (m['d'] as num?)?.toInt() ?? 0,
        bytes = (m['z'] as num?)?.toInt() ?? 0,
        rank = (m['p'] as num?)?.toInt() ?? 0;

  String urlOf(Chapter c) => c.file.startsWith('http') ? c.file : '$base/${Uri.encodeComponent(c.file)}';
}

/// A sheikh or a reader, with what is his in the library.
class Author {
  final String name;
  final List<Book> books = [];
  Author(this.name);
  int get secs => books.fold(0, (a, b) => a + b.secs);
  int get lessons => books.fold(0, (a, b) => a + b.n);
}

/// The library: every book, grouped by section and by sheikh. It opens at once from what came with
/// the app, then quietly takes a newer list when there is one.
class Library extends ChangeNotifier {
  Library._();
  static final Library I = Library._();

  bool ready = false, failed = false;
  int version = 0;
  List<Book> books = [];
  final Map<String, Book> byId = {};
  final Map<String, List<Book>> byCat = {};
  final List<Author> authors = [];
  List<String> cats = [];
  String _dir = '';

  /// The order of the sections on every page.
  static const order = ['العقيدة', 'التفسير', 'الحديث', 'الفقه', 'أصول الفقه', 'علوم القرآن', 'مصطلح الحديث', 'السيرة والتاريخ', 'اللغة العربية', 'الآداب وطلب العلم', 'الرقائق والمواعظ', 'الفتاوى واللقاءات', 'متفرقات'];

  Future<void> load() async {
    try {
      var text = await rootBundle.loadString('assets/catalog/books.json');
      var data = jsonDecode(text) as Map<String, dynamic>;
      if (!kIsWeb) {
        try {
          final d = Directory('${(await getApplicationSupportDirectory()).path}/catalog');
          if (!d.existsSync()) d.createSync(recursive: true);
          _dir = d.path;
          final f = File('$_dir/books.json');
          if (f.existsSync()) {
            final newer = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
            if (((newer['v'] as num?) ?? 0) > ((data['v'] as num?) ?? 0)) data = newer;
          }
        } catch (_) {}
      }
      _take(data);
      ready = true;
    } catch (_) {
      failed = true;
    }
    notifyListeners();
    refresh();
  }

  void _take(Map<String, dynamic> data) {
    version = (data['v'] as num?)?.toInt() ?? 0;
    books = [for (final m in data['books'] as List) Book.from(Map<String, dynamic>.from(m as Map))];
    byId
      ..clear()
      ..addEntries(books.map((b) => MapEntry(b.id, b)));
    byCat.clear();
    final who = <String, Author>{};
    for (final b in books) {
      byCat.putIfAbsent(b.cat, () => []).add(b);
      who.putIfAbsent(b.who, () => Author(b.who)).books.add(b);
    }
    cats = byCat.keys.toList()
      ..sort((a, b) {
        final x = order.indexOf(a), y = order.indexOf(b);
        return (x < 0 ? 99 : x).compareTo(y < 0 ? 99 : y);
      });
    authors
      ..clear()
      ..addAll(who.values.toList()..sort((a, b) => b.books.length.compareTo(a.books.length)));
  }

  /// Asks for a newer list, at most once in a few hours; nothing changes when there is none.
  Future<void> refresh() async {
    if (kIsWeb) return;
    try {
      final r = await http.get(Uri.parse('$kRemote/books.json')).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return;
      final text = utf8.decode(r.bodyBytes);
      final data = jsonDecode(text) as Map<String, dynamic>;
      if (((data['v'] as num?) ?? 0) <= version) return;
      if (_dir.isNotEmpty) File('$_dir/books.json').writeAsStringSync(text);
      _take(data);
      notifyListeners();
    } catch (_) {}
  }

  List<Chapter> _read(Book b, String text) {
    final d = jsonDecode(text) as Map<String, dynamic>;
    var i = 0;
    return [
      for (final c in d['ch'] as List)
        Chapter(b.id, i++, '${(c as List)[0]}', '${c[1]}', (c[2] as num).toInt(), c.length > 3 ? (c[3] as num).toInt() : 0)
    ];
  }

  /// The recordings of a book: from the phone when they are there, else brought once and kept.
  Future<List<Chapter>> chaptersOf(Book b) async {
    if (b.chapters != null) return b.chapters!;
    if (!kIsWeb && _dir.isNotEmpty) {
      final f = File('$_dir/${b.id}.json');
      if (f.existsSync()) {
        try {
          return b.chapters = _read(b, f.readAsStringSync());
        } catch (_) {}
      }
    }
    try {
      return b.chapters = _read(b, await rootBundle.loadString('assets/catalog/b/${b.id}.json'));
    } catch (_) {}
    final r = await http.get(Uri.parse('$kRemote/b/${b.id}.json')).timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw Exception('no chapters');
    final text = utf8.decode(r.bodyBytes);
    final list = _read(b, text);
    if (!kIsWeb && _dir.isNotEmpty) {
      try {
        File('$_dir/${b.id}.json').writeAsStringSync(text);
      } catch (_) {}
    }
    return b.chapters = list;
  }

  /// Every recording of every book, for the search; read once, in the background.
  bool allRead = false;
  Future<void> readAll() async {
    if (allRead) return;
    for (final b in books) {
      try {
        await chaptersOf(b);
      } catch (_) {}
    }
    allRead = true;
    notifyListeners();
  }
}

// ───────────────────────── words for numbers and time ─────────────────────────

String two(int n) => n.toString().padLeft(2, '0');

/// 1:02:03 or 2:03.
String clock(int s) {
  if (s < 0) s = 0;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
  return h > 0 ? '$h:${two(m)}:${two(x)}' : '$m:${two(x)}';
}

/// A length in words: «3 س 20 د», «45 د».
String span(int s) {
  final h = s ~/ 3600, m = (s % 3600) ~/ 60;
  if (h > 0) return m > 0 ? '$h س $m د' : '$h س';
  if (m > 0) return '$m د';
  return '$s ث';
}

String hoursOf(int s) {
  final h = (s / 3600).round();
  if (h <= 0) return span(s);
  if (h == 1) return 'ساعة';
  if (h == 2) return 'ساعتان';
  if (h <= 10) return '$h ساعات';
  return '$h ساعة';
}

String lessonsOf(int n) {
  if (n == 1) return 'مقطع واحد';
  if (n == 2) return 'مقطعان';
  if (n <= 10) return '$n مقاطع';
  return '$n مقطعًا';
}

String booksOf(int n) {
  if (n == 1) return 'كتاب واحد';
  if (n == 2) return 'كتابان';
  if (n <= 10) return '$n كتب';
  return '$n كتابًا';
}
