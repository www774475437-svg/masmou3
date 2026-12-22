import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/catalog.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

/// Which of the four places of the second page is shown; the first page sets it before it opens the page.
final exploreLens = ValueNotifier<int>(0);

/// The second page, in four places that are never mixed: the books, the series, the sheikhs, the sections.
class ExploreTab extends StatefulWidget {
  final ScrollController controller;
  const ExploreTab({super.key, required this.controller});
  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  int _sort = 0;
  String _cat = '';

  static const _sorts = ['الأشهر', 'الأقصر', 'الأطول', 'بالاسم'];

  List<Book> _sorted(List<Book> src) {
    final l = _cat.isEmpty ? [...src] : [for (final b in src) if (b.cat == _cat) b];
    switch (_sort) {
      case 1:
        l.sort((a, b) => a.secs.compareTo(b.secs));
      case 2:
        l.sort((a, b) => b.secs.compareTo(a.secs));
      case 3:
        l.sort((a, b) => a.title.compareTo(b.title));
    }
    return l;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I, exploreLens]),
        builder: (context, _) {
          final lib = Library.I;
          final top = MediaQuery.of(context).padding.top;
          final tab = exploreLens.value;
          final src = tab == 0 ? lib.kitabs : lib.sets;
          final cats = [for (final c in lib.cats) if (src.any((b) => b.cat == c)) c];
          if (_cat.isNotEmpty && !cats.contains(_cat)) _cat = '';
          final list = tab < 2 ? _sorted(src) : const <Book>[];
          return CustomScrollView(
            controller: widget.controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: top)),
              const SliverToBoxAdapter(child: PageHead(title: 'الأقسام')),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: LensTabs(items: const ['الكتب', 'السلاسل', 'المشايخ', 'الأقسام'], selected: tab, onChanged: (i) => exploreLens.value = i),
                ),
              ),
              if (!lib.ready)
                SliverToBoxAdapter(child: SizedBox(height: 300, child: Waiting(failed: lib.failed, onRetry: lib.load)))
              else if (tab < 2) ...[
                SliverToBoxAdapter(child: KindHead(tab == 0 ? kKitabs : kSets, '${tab == 0 ? booksOf(list.length) : setsOf(list.length)} · ${hoursOf(list.fold<int>(0, (a, b) => a + b.secs))}')),
                SliverToBoxAdapter(
                  child: Pills<String>(scroll: true, values: ['', ...cats], selected: _cat, label: (c) => c.isEmpty ? 'كل الأقسام' : c, onChanged: (c) => setState(() => _cat = c)),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 10),
                    child: Pills<int>(scroll: true, values: const [0, 1, 2, 3], selected: _sort, label: (i) => _sorts[i], onChanged: (i) => setState(() => _sort = i)),
                  ),
                ),
                BookRows(list),
              ] else if (tab == 2) ...[
                SliverToBoxAdapter(child: KindHead('المشايخ', '${lib.authors.length}')),
                SliverToBoxAdapter(child: RowsCard(indent: 75, children: [for (final a in lib.authors) AuthorTile(a)])),
              ] else ...[
                SliverToBoxAdapter(child: KindHead('الأقسام', '${lib.cats.length}')),
                const SliverToBoxAdapter(child: CatGrid()),
              ],
              SliverToBoxAdapter(child: SizedBox(height: barRoom(context) + 150)),
            ],
          );
        },
      );
}

/// The sections as cards, two in a row.
class CatGrid extends StatelessWidget {
  const CatGrid({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LayoutBuilder(builder: (context, c) {
          final w = (c.maxWidth - 12) / 2;
          return Wrap(spacing: 12, runSpacing: 12, children: [for (final cat in Library.I.cats) SizedBox(width: w, child: _CatCard(cat))]);
        }),
      );
}

class _CatCard extends StatelessWidget {
  final String cat;
  const _CatCard(this.cat);
  @override
  Widget build(BuildContext context) {
    final (icon, color) = lookOf(cat);
    final books = Library.I.byCat[cat] ?? const <Book>[];
    final secs = books.fold<int>(0, (a, b) => a + b.secs);
    return Pulse(
      low: 0.97,
      child: Material(
        color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            push(context, CatPage(cat));
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconSquare(icon, color: color, size: 44),
              const SizedBox(height: 12),
              Text(cat, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.4)),
              const SizedBox(height: 2),
              Text('${titlesOf(books.length)} · ${hoursOf(secs)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One section: its books, then its series, each under its own name.
class CatPage extends StatelessWidget {
  final String cat;
  const CatPage(this.cat, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I]),
        builder: (context, _) {
          final books = Library.I.byCat[cat] ?? const <Book>[];
          final kitabs = [for (final b in books) if (!b.series) b];
          final sets = [for (final b in books) if (b.series) b];
          final (icon, color) = lookOf(cat);
          return Scaffold(
            appBar: AppBar(title: Text(cat)),
            body: CustomScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Row(children: [
                      IconSquare(icon, color: color, size: 46),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text('${worksOf(books)} · ${hoursOf(books.fold<int>(0, (a, b) => a + b.secs))}',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                      ),
                    ]),
                  ),
                ),
                if (kitabs.isNotEmpty) ...[
                  SliverToBoxAdapter(child: KindHead(kKitabs, booksOf(kitabs.length))),
                  BookRows(kitabs),
                ],
                if (sets.isNotEmpty) ...[
                  SliverToBoxAdapter(child: KindHead(kSets, setsOf(sets.length))),
                  BookRows(sets),
                ],
                SliverToBoxAdapter(child: SizedBox(height: barRoom(context) + 150)),
              ],
            ),
          );
        },
      );
}

/// What a sheikh has in the library: his books section by section, then his series.
class AuthorPage extends StatelessWidget {
  final Author a;
  const AuthorPage(this.a, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I]),
        builder: (context, _) {
          final kitabs = a.kitabs, sets = a.sets;
          final groups = <String, List<Book>>{};
          for (final b in kitabs) {
            groups.putIfAbsent(b.cat, () => []).add(b);
          }
          final cats = Library.I.cats.where(groups.containsKey).toList();
          return Scaffold(
            appBar: AppBar(title: const SizedBox.shrink()),
            body: CustomScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                SliverToBoxAdapter(
                  child: Column(children: [
                    const SizedBox(height: 4),
                    Center(child: NameCircle(a.name, size: 92)),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(a.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.4)),
                    ),
                    const SizedBox(height: 4),
                    Text('${worksOf(a.books)} · ${lessonsOf(a.lessons)} · ${hoursOf(a.secs)}',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                  ]),
                ),
                if (kitabs.isNotEmpty) SliverToBoxAdapter(child: KindHead(kKitabs, booksOf(kitabs.length))),
                for (final c in cats) ...[
                  if (cats.length > 1)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 10, 24, 7),
                        child: Text('$c · ${groups[c]!.length}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: mutedOf(context))),
                      ),
                    ),
                  BookRows(groups[c]!),
                ],
                if (sets.isNotEmpty) ...[
                  SliverToBoxAdapter(child: KindHead(kSets, setsOf(sets.length))),
                  BookRows(sets),
                ],
                SliverToBoxAdapter(child: SizedBox(height: barRoom(context) + 150)),
              ],
            ),
          );
        },
      );
}
