import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/catalog.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

/// The second page: the library by section, by sheikh, or all of it in one list.
class ExploreTab extends StatefulWidget {
  final ScrollController controller;
  const ExploreTab({super.key, required this.controller});
  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  int _tab = 0;
  int _sort = 0;

  static const _sorts = ['الأشهر', 'الأقصر', 'الأطول', 'بالاسم'];

  List<Book> _sorted(List<Book> src) {
    final l = [...src];
    switch (_sort) {
      case 1:
        l.sort((a, b) => a.secs.compareTo(b.secs));
      case 2:
        l.sort((a, b) => b.secs.compareTo(a.secs));
      case 3:
        l.sort((a, b) => a.title.compareTo(b.title));
      default:
        l.sort((a, b) => b.rank.compareTo(a.rank));
    }
    return l;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I]),
        builder: (context, _) {
          final lib = Library.I;
          final top = MediaQuery.of(context).padding.top;
          return ListView(
            controller: widget.controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            children: [
              const PageHead(title: 'الأقسام'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: LensTabs(items: const ['الأقسام', 'المشايخ', 'كل الكتب'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
              ),
              if (!lib.ready)
                SizedBox(height: 300, child: Waiting(failed: lib.failed, onRetry: lib.load))
              else if (_tab == 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: LayoutBuilder(builder: (context, c) {
                    final w = (c.maxWidth - 12) / 2;
                    return Wrap(spacing: 12, runSpacing: 12, children: [for (final cat in lib.cats) SizedBox(width: w, child: _CatCard(cat))]);
                  }),
                )
              else if (_tab == 1)
                RowsCard(indent: 75, children: [for (final a in lib.authors) AuthorTile(a)])
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Pills<int>(scroll: true, values: const [0, 1, 2, 3], selected: _sort, label: (i) => _sorts[i], onChanged: (i) => setState(() => _sort = i)),
                ),
                RowsCard(children: [for (final b in _sorted(lib.books)) BookTile(b)]),
              ],
            ],
          );
        },
      );
}

class _CatCard extends StatelessWidget {
  final String cat;
  const _CatCard(this.cat);
  @override
  Widget build(BuildContext context) {
    final (icon, color) = lookOf(cat);
    final books = Library.I.byCat[cat] ?? const [];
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
              Text('${booksOf(books.length)} · ${hoursOf(secs)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The books of one section.
class CatPage extends StatelessWidget {
  final String cat;
  const CatPage(this.cat, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I]),
        builder: (context, _) {
          final books = Library.I.byCat[cat] ?? const <Book>[];
          final (icon, color) = lookOf(cat);
          return Scaffold(
            appBar: AppBar(title: Text(cat)),
            body: ListView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 150),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: Row(children: [
                    IconSquare(icon, color: color, size: 46),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text('${booksOf(books.length)} · ${hoursOf(books.fold<int>(0, (a, b) => a + b.secs))}',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                    ),
                  ]),
                ),
                RowsCard(children: [for (final b in books) BookTile(b)]),
              ],
            ),
          );
        },
      );
}

/// What a sheikh has in the library, section by section.
class AuthorPage extends StatelessWidget {
  final Author a;
  const AuthorPage(this.a, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I]),
        builder: (context, _) {
          final groups = <String, List<Book>>{};
          for (final b in a.books) {
            groups.putIfAbsent(b.cat, () => []).add(b);
          }
          final cats = Library.I.cats.where(groups.containsKey).toList();
          return Scaffold(
            appBar: AppBar(title: const SizedBox.shrink()),
            body: ListView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.only(bottom: barRoom(context) + 150),
              children: [
                const SizedBox(height: 4),
                Center(child: NameCircle(a.name, size: 92)),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(a.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.4)),
                ),
                const SizedBox(height: 4),
                Text('${booksOf(a.books.length)} · ${lessonsOf(a.lessons)} · ${hoursOf(a.secs)}',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                for (final c in cats) ...[
                  SectionHead(c),
                  RowsCard(children: [for (final b in groups[c]!) BookTile(b)]),
                ],
              ],
            ),
          );
        },
      );
}
