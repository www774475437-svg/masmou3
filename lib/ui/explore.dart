import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/catalog.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

/// Which part of the books page and of the sheikhs page is shown; the first page sets it before it opens them.
final booksLens = ValueNotifier<int>(0);
final peopleLens = ValueNotifier<int>(0);

/// The subject a book is looked for under: a book read aloud stands under what it is about.
String subjectOf(Book b) => b.subject.isEmpty ? b.cat : b.subject;

/// The books, in three places that are never mixed: read aloud, explained, and the series.
class BooksTab extends StatefulWidget {
  final ScrollController controller;
  const BooksTab({super.key, required this.controller});
  @override
  State<BooksTab> createState() => _BooksTabState();
}

class _BooksTabState extends State<BooksTab> {
  static const _sorts = [
    ('الأشهر أولًا', CupertinoIcons.flag),
    ('الأقصر أولًا', CupertinoIcons.sort_up),
    ('الأطول أولًا', CupertinoIcons.sort_down),
    ('بحسب الاسم', CupertinoIcons.textformat),
    ('بحسب المؤلف', CupertinoIcons.pencil),
  ];
  final _ctl = TextEditingController();
  int _sort = 0;
  bool _rows = false;
  String _cat = '', _q = '';

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  List<Book> _list(List<Book> src) {
    final words = norm(_q).split(' ').where((w) => w.isNotEmpty).toList();
    final l = [
      for (final b in src)
        if ((_cat.isEmpty || subjectOf(b) == _cat) && words.every(b.key.contains)) b
    ];
    switch (_sort) {
      case 1:
        l.sort((a, b) => a.secs.compareTo(b.secs));
      case 2:
        l.sort((a, b) => b.secs.compareTo(a.secs));
      case 3:
        l.sort((a, b) => a.title.compareTo(b.title));
      case 4:
        l.sort((a, b) => a.who == b.who ? a.title.compareTo(b.title) : a.who.compareTo(b.who));
    }
    return l;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I, booksLens]),
        builder: (context, _) {
          final lib = Library.I;
          final tab = booksLens.value;
          final src = [lib.reads, lib.kitabs, lib.sets][tab];
          final have = {for (final b in src) subjectOf(b)};
          final cats = [for (final c in lib.cats) if (have.contains(c)) c];
          final cat = _cat;
          if (cat.isNotEmpty && !have.contains(cat)) _cat = '';
          final list = _list(src);
          final count = tab == 2 ? setsOf(list.length) : booksOf(list.length);
          return CustomScrollView(
            controller: widget.controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: MediaQuery.of(context).padding.top)),
              const SliverToBoxAdapter(child: PageHead(title: 'الكتب')),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: LensTabs(items: const ['المقروءة', 'الشروح', 'السلاسل'], selected: tab, onChanged: (i) => booksLens.value = i),
                ),
              ),
              if (!lib.ready)
                SliverToBoxAdapter(child: SizedBox(height: 300, child: Waiting(failed: lib.failed, onRetry: lib.load)))
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SearchPill(controller: _ctl, hint: 'ابحث في ${const ['الكتب المقروءة', 'الشروح', 'السلاسل'][tab]}', onChanged: (v) => setState(() => _q = v)),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Pills<String>(scroll: true, values: ['', ...cats], selected: _cat, label: (c) => c.isEmpty ? 'الكل' : c, onChanged: (c) => setState(() => _cat = c)),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 10, 8),
                    child: Row(children: [
                      Expanded(
                        child: Text('$count · ${hoursOf(list.fold<int>(0, (a, b) => a + b.secs))}',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                      ),
                      Builder(
                        builder: (bctx) => IconButton(
                          tooltip: 'الترتيب',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(CupertinoIcons.arrow_up_arrow_down, size: 19, color: _sort == 0 ? inkOf(context) : toneOf(context)),
                          onPressed: () async {
                            final box = bctx.findRenderObject() as RenderBox;
                            final v = await showGlassMenu<int>(context, box.localToGlobal(box.size.center(Offset.zero)),
                                [for (var i = 0; i < _sorts.length; i++) MenuItem(i, _sorts[i].$1, i == _sort ? CupertinoIcons.checkmark_alt : _sorts[i].$2)]);
                            if (v != null && mounted) setState(() => _sort = v);
                          },
                        ),
                      ),
                      IconButton(
                        tooltip: _rows ? 'أغلفة' : 'قائمة',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(_rows ? CupertinoIcons.square_grid_2x2 : CupertinoIcons.list_bullet, size: 20, color: inkOf(context)),
                        onPressed: () => setState(() => _rows = !_rows),
                      ),
                    ]),
                  ),
                ),
                if (list.isEmpty)
                  const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 40), child: Nothing(CupertinoIcons.search, 'لم نجد شيئًا بهذه الكلمات هنا.')))
                else if (_rows)
                  BookRows(list)
                else
                  BookGrid(list),
              ],
              SliverToBoxAdapter(child: SizedBox(height: barRoom(context) + 150)),
            ],
          );
        },
      );
}

/// The men: the sheikhs who explain, the authors of the books read aloud, and those who read them.
class PeopleTab extends StatelessWidget {
  final ScrollController controller;
  const PeopleTab({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, peopleLens]),
        builder: (context, _) {
          final lib = Library.I;
          final tab = peopleLens.value;
          final list = [lib.sheikhs, lib.writers, lib.readers][tab];
          return ListView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top, bottom: barRoom(context) + 150),
            children: [
              const PageHead(title: 'المشايخ'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: LensTabs(items: const ['الشُّرّاح', 'المؤلفون', 'القرّاء'], selected: tab, onChanged: (i) => peopleLens.value = i),
              ),
              if (!lib.ready)
                SizedBox(height: 300, child: Waiting(failed: lib.failed, onRetry: lib.load))
              else if (list.isNotEmpty)
                RowsCard(indent: 75, children: [for (final a in list) AuthorTile(a)]),
            ],
          );
        },
      );
}

/// All the sections.
class SectionsTab extends StatelessWidget {
  final ScrollController controller;
  const SectionsTab({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Library.I,
        builder: (context, _) => ListView(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top, bottom: barRoom(context) + 150),
          children: [
            const PageHead(title: 'الأقسام'),
            const SizedBox(height: 6),
            if (!Library.I.ready) SizedBox(height: 300, child: Waiting(failed: Library.I.failed, onRetry: Library.I.load)) else const CatGrid(),
          ],
        ),
      );
}

/// The sections as coloured cards, two in a row.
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

/// A section: its colour, its name, and a book of it leaning out of the corner.
class _CatCard extends StatelessWidget {
  final String cat;
  const _CatCard(this.cat);
  @override
  Widget build(BuildContext context) {
    final (icon, color) = lookOf(cat);
    final books = Library.I.byCat[cat] ?? const <Book>[];
    final face = books.where((b) => b.image.isNotEmpty).firstOrNull ?? books.firstOrNull;
    return Pulse(
      low: 0.97,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: color,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              push(context, CatPage(cat));
            },
            child: Ink(
              height: 118,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color.lerp(color, Colors.white, 0.10)!, Color.lerp(color, Colors.black, 0.22)!]),
              ),
              child: Stack(children: [
                if (face != null)
                  PositionedDirectional(
                    end: -10,
                    bottom: -26,
                    child: Transform.rotate(
                      angle: 0.24,
                      child: DecoratedBox(
                        decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 4))]),
                        child: BookCover(face, width: 66),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, size: 24, color: Colors.white),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 44),
                      child: Text(cat, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.3, color: Colors.white)),
                    ),
                    const SizedBox(height: 2),
                    Text(titlesOf(books.length), maxLines: 1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xDDFFFFFF))),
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

/// One section: its books, then its series, each under its own name.
class CatPage extends StatelessWidget {
  final String cat;
  const CatPage(this.cat, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I]),
        builder: (context, _) {
          final books = Library.I.byCat[cat] ?? const <Book>[];
          final reads = [for (final b in books) if (b.read) b];
          final kitabs = [for (final b in books) if (!b.series && !b.read) b];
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
                if (reads.isNotEmpty) ...[
                  SliverToBoxAdapter(child: KindHead(kRead, booksOf(reads.length))),
                  BookGrid(reads),
                ],
                if (kitabs.isNotEmpty) ...[
                  SliverToBoxAdapter(child: KindHead(kKitabs, booksOf(kitabs.length))),
                  BookGrid(kitabs),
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
          final reads = [for (final b in a.books) if (b.read) b];
          final kitabs = [for (final b in a.kitabs) if (!b.read) b], sets = a.sets;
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
                if (reads.isNotEmpty) ...[
                  SliverToBoxAdapter(child: KindHead(kRead, booksOf(reads.length))),
                  BookGrid(reads),
                ],
                if (kitabs.isNotEmpty) SliverToBoxAdapter(child: KindHead(kKitabs, booksOf(kitabs.length))),
                for (final c in cats) ...[
                  if (cats.length > 1)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 10, 24, 7),
                        child: Text('$c · ${groups[c]!.length}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: mutedOf(context))),
                      ),
                    ),
                  BookGrid(groups[c]!),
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
