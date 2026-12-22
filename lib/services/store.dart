import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog.dart';

/// What the listener keeps on his phone: the look he chose, where he stopped in every book,
/// his marks, his lists, and the days he listened.
class Store extends ChangeNotifier {
  Store._();
  static final Store I = Store._();
  late SharedPreferences _p;

  int themeMode = 0; // 0 as the phone, 1 light, 2 dark
  int tone = 0;
  double speed = 1;
  int back = 10, fwd = 30; // seconds of the two jump buttons
  int goal = 10; // minutes he wants to listen every day
  bool autoNext = true; // the next recording follows by itself
  bool wifiOnly = false;

  final Set<String> favs = {}; // books he starred
  final Set<String> heard = {}; // recordings listened to the end (book/index)
  final Map<String, int> places = {}; // recording → the second he stopped at
  final Map<String, int> done = {}; // book → seconds of its finished recordings
  List<Map<String, dynamic>> recent = []; // {b, c, pos, at}: one line for each book, newest first
  final Set<String> closed = {}; // hint cards he closed

  /// His own lists of books: the first is always there, the rest he names himself.
  static const kLater = 'للاستماع لاحقًا';
  final Map<String, List<String>> lists = {kLater: []};

  /// A mark at a minute of a recording: {id, b, c, t, pos, color, text, at}
  List<Map<String, dynamic>> marks = [];

  int listenSecs = 0;
  final Map<String, int> days = {}; // 2026-12-22 → seconds
  int firstOpen = 0;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    themeMode = _p.getInt('theme') ?? 0;
    tone = _p.getInt('tone') ?? 0;
    speed = _p.getDouble('speed') ?? 1;
    back = _p.getInt('back') ?? 10;
    fwd = _p.getInt('fwd') ?? 30;
    goal = _p.getInt('goal') ?? 10;
    autoNext = _p.getBool('auto_next') ?? true;
    wifiOnly = _p.getBool('wifi_only') ?? false;
    listenSecs = _p.getInt('listen_secs') ?? 0;
    firstOpen = _p.getInt('first_open') ?? 0;
    if (firstOpen == 0) {
      firstOpen = DateTime.now().millisecondsSinceEpoch;
      _p.setInt('first_open', firstOpen);
    }
    favs.addAll(_p.getStringList('favs') ?? const []);
    heard.addAll(_p.getStringList('heard') ?? const []);
    closed.addAll(_p.getStringList('closed') ?? const []);
    try {
      days.addAll(Map<String, int>.from(jsonDecode(_p.getString('listen_days') ?? '{}') as Map));
    } catch (_) {}
    try {
      (jsonDecode(_p.getString('places') ?? '{}') as Map<String, dynamic>).forEach((k, v) => places[k] = (v as num).toInt());
      (jsonDecode(_p.getString('done') ?? '{}') as Map<String, dynamic>).forEach((k, v) => done[k] = (v as num).toInt());
      recent = [for (final r in jsonDecode(_p.getString('recent') ?? '[]') as List) Map<String, dynamic>.from(r as Map)];
    } catch (_) {}
    try {
      (jsonDecode(_p.getString('lists') ?? '{}') as Map<String, dynamic>).forEach((k, v) => lists[k] = [for (final r in v as List) '$r']);
      marks = [for (final r in jsonDecode(_p.getString('marks') ?? '[]') as List) Map<String, dynamic>.from(r as Map)];
    } catch (_) {}
    lists.putIfAbsent(kLater, () => []);
  }

  // ───────── the look and the player's habits ─────────

  void setTheme(int m) {
    themeMode = m;
    _p.setInt('theme', m);
    notifyListeners();
  }

  void setTone(int t) {
    tone = t;
    _p.setInt('tone', t);
    notifyListeners();
  }

  void setSpeed(double s) {
    speed = s;
    _p.setDouble('speed', s);
    notifyListeners();
  }

  void setJumps({int? b, int? f}) {
    if (b != null) {
      back = b;
      _p.setInt('back', b);
    }
    if (f != null) {
      fwd = f;
      _p.setInt('fwd', f);
    }
    notifyListeners();
  }

  void setGoal(int minutes) {
    goal = minutes;
    _p.setInt('goal', minutes);
    notifyListeners();
  }

  void setAutoNext(bool v) {
    autoNext = v;
    _p.setBool('auto_next', v);
    notifyListeners();
  }

  void setWifiOnly(bool v) {
    wifiOnly = v;
    _p.setBool('wifi_only', v);
    notifyListeners();
  }

  void closeHint(String id) {
    closed.add(id);
    _p.setStringList('closed', closed.toList());
    notifyListeners();
  }

  // ───────── starred books and lists ─────────

  bool toggleFav(String book) {
    final on = !favs.remove(book);
    if (on) favs.add(book);
    _p.setStringList('favs', favs.toList());
    notifyListeners();
    return on;
  }

  void _keepLists() {
    _p.setString('lists', jsonEncode(lists));
    notifyListeners();
  }

  bool inList(String name, String book) => lists[name]?.contains(book) ?? false;
  bool inAnyList(String book) => lists.values.any((l) => l.contains(book));

  /// Puts the book in the list, or takes it out when it is there. True when it is now in.
  bool toggleInList(String name, String book) {
    final l = lists.putIfAbsent(name, () => []);
    final had = l.remove(book);
    if (!had) l.insert(0, book);
    _keepLists();
    return !had;
  }

  bool addList(String name) {
    name = name.trim();
    if (name.isEmpty || lists.containsKey(name)) return false;
    lists[name] = [];
    _keepLists();
    return true;
  }

  void removeList(String name) {
    if (name == kLater) {
      lists[kLater] = [];
    } else {
      lists.remove(name);
    }
    _keepLists();
  }

  bool renameList(String from, String to) {
    to = to.trim();
    if (from == kLater || to.isEmpty || lists.containsKey(to) || !lists.containsKey(from)) return false;
    final out = <String, List<String>>{};
    lists.forEach((k, v) => out[k == from ? to : k] = v);
    lists
      ..clear()
      ..addAll(out);
    _keepLists();
    return true;
  }

  // ───────── marks at a minute ─────────

  void _keepMarks() {
    _p.setString('marks', jsonEncode(marks));
    notifyListeners();
  }

  void addMark(Chapter c, int pos, int color, String text) {
    marks.insert(0, {
      'id': DateTime.now().millisecondsSinceEpoch,
      'b': c.book,
      'c': c.i,
      't': c.name,
      'pos': pos,
      'color': color,
      'text': text.trim(),
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    _keepMarks();
  }

  void editMark(int id, {String? text, int? color}) {
    for (final m in marks) {
      if (m['id'] == id) {
        if (text != null) m['text'] = text.trim();
        if (color != null) m['color'] = color;
      }
    }
    _keepMarks();
  }

  void removeMark(int id) {
    marks.removeWhere((x) => x['id'] == id);
    _keepMarks();
  }

  List<Map<String, dynamic>> marksOfBook(String book) => marks.where((x) => x['b'] == book).toList()
    ..sort((a, b) {
      final c = (a['c'] as num).compareTo(b['c'] as num);
      return c != 0 ? c : (a['pos'] as num).compareTo(b['pos'] as num);
    });

  List<Map<String, dynamic>> marksOf(Chapter c) =>
      marks.where((x) => x['b'] == c.book && x['c'] == c.i).toList()..sort((a, b) => (a['pos'] as num).compareTo(b['pos'] as num));

  // ───────── where he stopped ─────────

  void _keepPlaces() {
    _p.setString('recent', jsonEncode(recent));
    _p.setString('places', jsonEncode(places));
  }

  /// Where he is in a recording; kept so «تابع الاستماع» brings him back to the very second.
  void keepPlace(Chapter c, int seconds, {bool silent = true}) {
    places[c.key] = seconds;
    recent.removeWhere((r) => r['b'] == c.book);
    recent.insert(0, {'b': c.book, 'c': c.i, 'pos': seconds, 'at': DateTime.now().millisecondsSinceEpoch});
    if (recent.length > 60) recent = recent.sublist(0, 60);
    if (places.length > 1500) {
      for (final k in places.keys.take(places.length - 1500).toList()) {
        places.remove(k);
      }
    }
    _keepPlaces();
    if (!silent) notifyListeners();
  }

  Map<String, dynamic>? lastOf(String book) {
    for (final r in recent) {
      if (r['b'] == book) return r;
    }
    return null;
  }

  void markHeard(Chapter c) {
    if (!heard.add(c.key)) return;
    places.remove(c.key);
    done[c.book] = (done[c.book] ?? 0) + c.secs;
    _p.setStringList('heard', heard.toList());
    _p.setString('done', jsonEncode(done));
    _p.setString('places', jsonEncode(places));
    notifyListeners();
  }

  void unmarkHeard(Chapter c) {
    if (!heard.remove(c.key)) return;
    final left = (done[c.book] ?? 0) - c.secs;
    if (left > 0) {
      done[c.book] = left;
    } else {
      done.remove(c.book);
    }
    _p.setStringList('heard', heard.toList());
    _p.setString('done', jsonEncode(done));
    notifyListeners();
  }

  /// How much of the book he has heard, from 0 to 1.
  double progress(Book b) {
    if (b.secs <= 0) return 0;
    var s = done[b.id] ?? 0;
    final r = lastOf(b.id);
    if (r != null && !heard.contains('${b.id}/${r['c']}')) s += (r['pos'] as num).toInt();
    return (s / b.secs).clamp(0.0, 1.0);
  }

  bool finished(Book b) => b.secs > 0 && (done[b.id] ?? 0) >= b.secs * 0.985;

  void forgetBook(String book) {
    recent.removeWhere((r) => r['b'] == book);
    _keepPlaces();
    notifyListeners();
  }

  /// Begins the book again from nothing.
  void resetBook(String book) {
    recent.removeWhere((r) => r['b'] == book);
    heard.removeWhere((k) => k.startsWith('$book/'));
    places.removeWhere((k, _) => k.startsWith('$book/'));
    done.remove(book);
    _p.setStringList('heard', heard.toList());
    _p.setString('done', jsonEncode(done));
    _keepPlaces();
    notifyListeners();
  }

  // ───────── a copy of everything, to carry to another phone ─────────

  /// All that is his, as one line of text he can keep anywhere.
  String export() => jsonEncode({
        'app': 'masmou',
        'v': 1,
        'theme': themeMode,
        'tone': tone,
        'speed': speed,
        'back': back,
        'fwd': fwd,
        'goal': goal,
        'autoNext': autoNext,
        'favs': favs.toList(),
        'heard': heard.toList(),
        'places': places,
        'done': done,
        'recent': recent,
        'lists': lists,
        'marks': marks,
        'days': days,
        'listenSecs': listenSecs,
        'firstOpen': firstOpen,
      });

  /// Takes a copy made by [export] in place of what is here. False when the text is not such a copy.
  bool restore(String text) {
    try {
      final m = jsonDecode(text.trim()) as Map<String, dynamic>;
      if (m['app'] != 'masmou') return false;
      final f = Set<String>.from((m['favs'] as List).map((e) => '$e'));
      final h = Set<String>.from((m['heard'] as List).map((e) => '$e'));
      final pl = <String, int>{for (final e in (m['places'] as Map).entries) '${e.key}': (e.value as num).toInt()};
      final dn = <String, int>{for (final e in (m['done'] as Map).entries) '${e.key}': (e.value as num).toInt()};
      final rc = [for (final r in m['recent'] as List) Map<String, dynamic>.from(r as Map)];
      final ls = <String, List<String>>{for (final e in (m['lists'] as Map).entries) '${e.key}': [for (final x in e.value as List) '$x']};
      final mk = [for (final r in m['marks'] as List) Map<String, dynamic>.from(r as Map)];
      final dy = <String, int>{for (final e in (m['days'] as Map).entries) '${e.key}': (e.value as num).toInt()};
      themeMode = (m['theme'] as num?)?.toInt() ?? themeMode;
      tone = ((m['tone'] as num?)?.toInt() ?? tone).clamp(0, 4);
      speed = (m['speed'] as num?)?.toDouble() ?? speed;
      back = (m['back'] as num?)?.toInt() ?? back;
      fwd = (m['fwd'] as num?)?.toInt() ?? fwd;
      goal = (m['goal'] as num?)?.toInt() ?? goal;
      autoNext = m['autoNext'] as bool? ?? autoNext;
      listenSecs = (m['listenSecs'] as num?)?.toInt() ?? listenSecs;
      firstOpen = (m['firstOpen'] as num?)?.toInt() ?? firstOpen;
      favs
        ..clear()
        ..addAll(f);
      heard
        ..clear()
        ..addAll(h);
      places
        ..clear()
        ..addAll(pl);
      done
        ..clear()
        ..addAll(dn);
      recent = rc;
      lists
        ..clear()
        ..addAll(ls);
      lists.putIfAbsent(kLater, () => []);
      marks = mk;
      days
        ..clear()
        ..addAll(dy);
      _p.setInt('theme', themeMode);
      _p.setInt('tone', tone);
      _p.setDouble('speed', speed);
      _p.setInt('back', back);
      _p.setInt('fwd', fwd);
      _p.setInt('goal', goal);
      _p.setBool('auto_next', autoNext);
      _p.setInt('listen_secs', listenSecs);
      _p.setInt('first_open', firstOpen);
      _p.setStringList('favs', favs.toList());
      _p.setStringList('heard', heard.toList());
      _p.setString('done', jsonEncode(done));
      _p.setString('listen_days', jsonEncode(days));
      _p.setString('lists', jsonEncode(lists));
      _p.setString('marks', jsonEncode(marks));
      _keepPlaces();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ───────── the days he listened ─────────

  static String dayKey(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

  int get todaySecs => days[dayKey(DateTime.now())] ?? 0;

  /// Seconds that passed while a recording played.
  void addListen(int secs) {
    if (secs <= 0 || secs > 30) return;
    final before = todaySecs;
    listenSecs += secs;
    final k = dayKey(DateTime.now());
    days[k] = before + secs;
    _p.setInt('listen_secs', listenSecs);
    if (days.length > 800) days.remove((days.keys.toList()..sort()).first);
    _p.setString('listen_days', jsonEncode(days));
    // the home page hears of it when a minute turns, or the day's goal is reached
    if ((before + secs) ~/ 60 != before ~/ 60) notifyListeners();
  }

  /// Days in a row up to today on which he listened at least a minute.
  int get streak {
    var n = 0;
    var d = DateTime.now();
    if ((days[dayKey(d)] ?? 0) < 60) d = d.subtract(const Duration(days: 1));
    while ((days[dayKey(d)] ?? 0) >= 60) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  int get bestStreak {
    final keys = days.keys.where((k) => (days[k] ?? 0) >= 60).toList()..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final k in keys) {
      final d = DateTime.tryParse(k);
      if (d == null) continue;
      run = (prev != null && d.difference(prev).inDays == 1) ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  int get activeDays => days.values.where((v) => v >= 60).length;
}
