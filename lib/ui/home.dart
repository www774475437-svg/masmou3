import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/catalog.dart';
import '../services/player.dart';
import '../services/store.dart';
import 'book_page.dart';
import 'explore.dart';
import 'kit.dart';
import 'pages.dart';
import 'parts.dart';
import 'search.dart';

/// The first page: today's goal, where he stopped, a book to begin with, and a shelf for each section.
class HomeTab extends StatelessWidget {
  final VoidCallback onExplore;
  final ScrollController controller;
  const HomeTab({super.key, required this.onExplore, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Library.I, Store.I]),
      builder: (context, _) {
        final lib = Library.I;
        final top = MediaQuery.of(context).padding.top;
        if (!lib.ready) {
          return Column(children: [
            SizedBox(height: top),
            const _Head(),
            Expanded(child: Waiting(failed: lib.failed, onRetry: lib.load)),
          ]);
        }
        final recent = Store.I.recent.where((r) => lib.byId['${r['b']}'] != null && !Store.I.finished(lib.byId['${r['b']}']!)).take(10).toList();
        final first = lib.books.isEmpty ? null : lib.books.first;
        final kitabs = lib.pick(lib.kitabs, 14), sets = lib.pick(lib.sets, 14);
        void open(int lens) {
          exploreLens.value = lens;
          onExplore();
        }

        return RefreshIndicator(
          color: toneOf(context),
          edgeOffset: top,
          onRefresh: lib.refresh,
          child: ListView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            children: [
              const _Head(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                child: _SearchDoor(onTap: () => push(context, const SearchPage())),
              ),
              const Padding(padding: EdgeInsets.only(top: 10), child: _GoalCard()),
              if (recent.isNotEmpty) ...[
                const SectionHead('تابع الاستماع'),
                SizedBox(
                  height: 146,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: recent.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => _Resume(recent[i]),
                  ),
                ),
              ],
              if (recent.isEmpty && first != null) ...[
                const SectionHead('ابدأ من هنا'),
                _Featured(first),
              ],
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  _Figure('${lib.books.length}', 'كتابًا وسلسلة', CupertinoIcons.book),
                  const SizedBox(width: 10),
                  _Figure(fig(lib.books.fold<int>(0, (a, b) => a + b.n)), 'مقطعًا', CupertinoIcons.waveform),
                  const SizedBox(width: 10),
                  _Figure(fig((lib.books.fold<int>(0, (a, b) => a + b.secs) / 3600).round()), 'ساعة', CupertinoIcons.clock),
                ]),
              ),
              // four places, never mixed: the books, the series, the sheikhs, the sections
              if (kitabs.isNotEmpty) ...[
                SectionHead(kKitabs, onAll: () => open(0)),
                _Shelf(kitabs),
              ],
              if (sets.isNotEmpty) ...[
                SectionHead(kSets, onAll: () => open(1)),
                _Shelf(sets),
              ],
              SectionHead('المشايخ', onAll: () => open(2)),
              RowsCard(indent: 75, children: [for (final a in lib.authors.take(6)) AuthorTile(a)]),
              SectionHead('الأقسام', onAll: () => open(3)),
              const CatGrid(),
            ],
          ),
        );
      },
    );
  }
}

/// 12,345 → 12,345 with a comma, in the digits 1 2 3.
String fig(int n) {
  final s = '$n';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

class _Head extends StatelessWidget {
  const _Head();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
        child: Row(children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset('assets/images/icon.png', fit: BoxFit.cover),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مسموع', style: TextStyle(fontSize: 29, fontWeight: FontWeight.w800, height: 1.25)),
              Text('مكتبة الشروح والكتب الصوتية', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context), height: 1.3)),
            ]),
          ),
          GlassCircle(CupertinoIcons.chart_bar_alt_fill, tip: 'إحصائياتي', onTap: () => push(context, const StatsPage())),
        ]),
      );
}

class _SearchDoor extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchDoor({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Pulse(
      low: 0.98,
      child: Material(
        color: dark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(children: [
              const SizedBox(width: 14),
              Icon(CupertinoIcons.search, size: 20, color: mutedOf(context)),
              const SizedBox(width: 8),
              Text('ابحث عن كتاب أو شيخ أو باب', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: mutedOf(context))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Today's listening against the goal he set, and the days in a row.
class _GoalCard extends StatelessWidget {
  const _GoalCard();
  @override
  Widget build(BuildContext context) {
    final s = Store.I;
    final mins = s.todaySecs ~/ 60;
    final frac = (s.todaySecs / (s.goal * 60)).clamp(0.0, 1.0);
    final done = frac >= 1;
    final tone = toneOf(context);
    final dark = isDark(context);
    return Sheet(
      onTap: () => push(context, const StatsPage()),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(children: [
        SizedBox(
          width: 58,
          height: 58,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox(
              width: 58,
              height: 58,
              child: CircularProgressIndicator(
                value: frac,
                strokeWidth: 5.5,
                strokeCap: StrokeCap.round,
                backgroundColor: dark ? Colors.white12 : const Color(0x14000000),
                color: done ? kGreen : tone,
              ),
            ),
            done
                ? const Icon(CupertinoIcons.checkmark_alt, color: kGreen, size: 26)
                : Text('$mins', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(done ? 'أتممت هدف اليوم' : 'هدفك ${s.goal} ${s.goal <= 10 ? 'دقائق' : 'دقيقة'} كل يوم', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.4)),
            const SizedBox(height: 2),
            Text(
              done ? 'استمعت اليوم $mins دقيقة' : (mins == 0 ? 'ابدأ اليوم ولو بدقائق' : 'بقي ${s.goal - mins} د لتتم هدف اليوم'),
              style: TextStyle(fontSize: 13, color: mutedOf(context), height: 1.4),
            ),
          ]),
        ),
        Container(width: 0.6, height: 40, color: dark ? Colors.white12 : const Color(0x1F3C3C43)),
        const SizedBox(width: 14),
        Column(children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.flame_fill, size: 19, color: s.streak > 0 ? const Color(0xFFFF9500) : mutedOf(context)),
            const SizedBox(width: 4),
            Text('${s.streak}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
          ]),
          Text('أيام متتالية', style: TextStyle(fontSize: 11.5, color: mutedOf(context), height: 1.5)),
        ]),
      ]),
    );
  }
}

/// A book he stopped in: a touch goes on from the very second.
class _Resume extends StatelessWidget {
  final Map<String, dynamic> r;
  const _Resume(this.r);
  @override
  Widget build(BuildContext context) {
    final b = Library.I.byId['${r['b']}']!;
    final p = Store.I.progress(b);
    final ci = (r['c'] as num).toInt();
    final dark = isDark(context);
    return Pulse(
      low: 0.97,
      child: Material(
        color: dark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            playBook(context, b);
          },
          onLongPress: () => bookMenu(context, null, b),
          child: SizedBox(
            width: 292,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                BookCover(b, width: 84),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.45)),
                    const SizedBox(height: 2),
                    Text(b.chapters != null && ci < b.chapters!.length ? b.chapters![ci].name : 'المقطع ${ci + 1} · ${shortName(b.who)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: mutedOf(context), height: 1.5)),
                    const Spacer(),
                    Row(children: [
                      Expanded(child: ProgressLine(p)),
                      const SizedBox(width: 8),
                      Text('${(p * 100).round().clamp(1, 99)}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: toneOf(context))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: dark ? Colors.white : const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(20)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(CupertinoIcons.play_fill, size: 13, color: dark ? Colors.black : Colors.white),
                          const SizedBox(width: 5),
                          Text('تابع', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: dark ? Colors.black : Colors.white)),
                        ]),
                      ),
                      const Spacer(),
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => push(context, BookPage(b)),
                        child: Padding(padding: const EdgeInsets.all(6), child: Icon(CupertinoIcons.list_bullet, size: 19, color: mutedOf(context))),
                      ),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The book the library opens with, when he has not begun anything yet.
class _Featured extends StatelessWidget {
  final Book b;
  const _Featured(this.b);
  @override
  Widget build(BuildContext context) => Sheet(
        onTap: () => push(context, BookPage(b)),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          BookCover(b, width: 104),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.45)),
              const SizedBox(height: 2),
              Text(b.who, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: toneOf(context), height: 1.5)),
              const SizedBox(height: 4),
              Text('${lessonsOf(b.n)} · ${hoursOf(b.secs)}', style: TextStyle(fontSize: 13, color: mutedOf(context))),
              const SizedBox(height: 12),
              SizedBox(
                width: 150,
                child: SoftButton(height: 44, label: 'ابدأ الاستماع', icon: CupertinoIcons.play_fill, onTap: () => playBook(context, b)),
              ),
            ]),
          ),
        ]),
      );
}

class _Figure extends StatelessWidget {
  final String value, label;
  final IconData icon;
  const _Figure(this.value, this.label, this.icon);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white, borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Icon(icon, size: 20, color: toneOf(context)),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
            Text(label, style: TextStyle(fontSize: 12, color: mutedOf(context), height: 1.6)),
          ]),
        ),
      );
}

/// A book standing on a shelf of its section.
/// A row of covers that slides sideways.
class _Shelf extends StatelessWidget {
  final List<Book> books;
  const _Shelf(this.books);
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 236,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: books.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (_, i) => _ShelfBook(books[i]),
        ),
      );
}

class _ShelfBook extends StatelessWidget {
  final Book b;
  const _ShelfBook(this.b);
  @override
  Widget build(BuildContext context) {
    final p = Store.I.progress(b);
    final now = Player.I.book?.id == b.id;
    return Pulse(
      low: 0.96,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          push(context, BookPage(b));
        },
        onLongPress: () => bookMenu(context, null, b),
        child: SizedBox(
          width: 116,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark(context) ? 0.4 : 0.16), blurRadius: 12, offset: const Offset(0, 6))],
              ),
              child: BookCover(b, width: 116),
            ),
            const SizedBox(height: 9),
            if (p > 0.001 || now) ...[ProgressLine(Store.I.finished(b) ? 1 : p, height: 3), const SizedBox(height: 5)],
            Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.4)),
            Text(shortName(b.who), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: mutedOf(context), height: 1.5)),
          ]),
        ),
      ),
    );
  }
}
