import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../services/player.dart';
import '../services/store.dart';
import 'book_page.dart';
import 'explore.dart';
import 'more.dart';
import 'pages.dart';
import 'player_ui.dart';
import 'search.dart';

/// Pictures of single pages, for checking their look and for the store. Empty in every real build:
/// it is on only in a web copy built with SHOTS=true, and then the address chooses the page.
const kShots = kIsWeb && bool.fromEnvironment('SHOTS');

Map<String, String> get _q => Uri.base.queryParameters;
int get shotTheme => _q['dark'] == '1' ? 2 : 1;
int get shotTab => int.tryParse(_q['tab'] ?? '0') ?? 0;

/// A listener who has been here a while: books begun, marks, lists and days of listening.
Future<void> seedShots() async {
  if (_q['fresh'] == '1') return;
  final s = Store.I;
  final lib = Library.I;
  if (s.recent.isNotEmpty) return;
  final now = DateTime.now();
  const mins = [14, 22, 9, 31, 12, 18, 26, 0, 11, 16, 24, 7, 13, 20, 28, 15, 0, 12, 19, 33, 10, 17, 21, 8, 25, 14, 12, 23, 18, 7];
  for (var i = 0; i < mins.length; i++) {
    final k = Store.dayKey(now.subtract(Duration(days: i)));
    s.days[k] = mins[i] * 60;
    s.listenSecs += mins[i] * 60;
  }
  Future<void> begin(int at, int upTo, int pos) async {
    if (at >= lib.books.length) return;
    final b = lib.books[at];
    final ch = await lib.chaptersOf(b);
    for (var i = 0; i < upTo && i < ch.length; i++) {
      s.markHeard(ch[i]);
    }
    if (upTo < ch.length) s.keepPlace(ch[upTo], pos);
  }

  await begin(3, 21, 400);
  await begin(1, 9, 1310);
  await begin(2, 24, 0);
  await begin(0, 11, 718);
  s.toggleFav(lib.books[0].id);
  s.toggleFav(lib.books[2].id);
  s.toggleFav(lib.books[5].id);
  s.toggleInList(Store.kLater, lib.books[4].id);
  s.toggleInList(Store.kLater, lib.books[6].id);
  s.addList('كتب العقيدة');
  s.toggleInList('كتب العقيدة', lib.books[1].id);
  final ch = await lib.chaptersOf(lib.books[0]);
  s.addMark(ch[11], 372, 0, 'الصبر ثلاثة أنواع: على الطاعة، وعن المعصية، وعلى أقدار الله.');
  s.addMark(ch[11], 905, 2, '');
  s.addMark(ch[4], 1130, 1, 'فائدة في حديث «إنما الأعمال بالنيات» تُراجع.');
  s.addMark(ch[8], 244, 3, 'شرط قبول التوبة.');
}

/// Opens the page the address asks for, over the main page.
Future<void> openShot(BuildContext context, NavigatorState nav) async {
  final shot = _q['shot'] ?? '';
  final lib = Library.I;
  booksLens.value = int.tryParse(_q['lens'] ?? '0') ?? 0;
  peopleLens.value = booksLens.value;
  if (_q['review'] == '1') await lib.setReview(true);
  if (shot.isEmpty || lib.books.isEmpty) return;
  final b = lib.byId[_q['id']] ?? lib.books[int.tryParse(_q['book'] ?? '0') ?? 0];
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (!context.mounted) return;
  Widget? page;
  switch (shot) {
    case 'book':
      page = BookPage(b);
    case 'cat':
      page = CatPage(lib.cats[int.tryParse(_q['cat'] ?? '0') ?? 0]);
    case 'author':
      page = AuthorPage(lib.authors[int.tryParse(_q['who'] ?? '0') ?? 0]);
    case 'settings':
      page = const SettingsPage();
    case 'stats':
      page = const StatsPage();
    case 'search':
      page = const SearchPage();
    case 'privacy':
      page = const PrivacyPage();
  }
  if (page != null) nav.push(MaterialPageRoute(builder: (_) => page!));
  if (shot == 'chapters' && context.mounted) {
    nav.push(MaterialPageRoute(builder: (_) => BookPage(b)));
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (context.mounted) showChapters(nav.context, b);
  }
  if (shot == 'mini' || shot == 'player') {
    final ch = await lib.chaptersOf(b);
    await Player.I.open(b, ch, 11, from: 718, play: false);
    if (shot == 'player' && context.mounted) openPlayer(context);
  }
}
