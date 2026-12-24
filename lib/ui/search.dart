import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/catalog.dart';
import '../services/store.dart';
import 'book_page.dart';
import 'explore.dart';
import 'kit.dart';
import 'parts.dart';

/// One search over everything: the books, the sheikhs, the sections, and the name of every recording.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _ctl = TextEditingController();
  String _q = '';
  int _kind = 0;
  Timer? _wait;

  static const _kinds = ['الكل', 'الكتب', 'السلاسل', 'المشايخ', 'الأقسام', 'المقاطع'];
  static const _try = ['التوحيد', 'رياض الصالحين', 'الصلاة', 'الصيام', 'الحج', 'النكاح', 'البيوع', 'طلب العلم', 'التفسير', 'الإخلاص'];

  @override
  void initState() {
    super.initState();
    // the names of all recordings are read once, quietly, so they can be searched
    Library.I.readAll().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _set(String v) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _q = v.trim());
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lib = Library.I;
    final q = norm(_q);
    final words = q.split(' ').where((w) => w.isNotEmpty).toList();
    bool hit(String key) => words.every(key.contains);

    final books = q.isEmpty ? <Book>[] : lib.books.where((b) => hit(b.key)).toList();
    final kitabs = [for (final b in books) if (!b.series) b], sets = [for (final b in books) if (b.series) b];
    final authors = q.isEmpty ? <Author>[] : [...lib.authors, ...lib.readers].where((a) => hit(norm('${a.name} ${shortName(a.name)}'))).toList();
    final cats = q.isEmpty ? <String>[] : lib.cats.where((c) => hit(norm(c))).toList();
    final chapters = <(Book, Chapter)>[];
    var more = false;
    if (q.length >= 2 && (_kind == 0 || _kind == 5)) {
      final cap = _kind == 5 ? 200 : 30;
      outer:
      for (final b in lib.books) {
        final ch = b.chapters;
        if (ch == null) continue;
        for (final c in ch) {
          if (hit(norm(c.title))) {
            if (chapters.length >= cap) {
              more = true;
              break outer;
            }
            chapters.add((b, c));
          }
        }
      }
    }
    final nothing = q.isNotEmpty && books.isEmpty && authors.isEmpty && cats.isEmpty && chapters.isEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: SearchPill(autofocus: true, controller: _ctl, hint: 'ابحث عن كتاب أو شيخ أو باب', onChanged: _set),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 150),
        children: [
          if (q.isEmpty) ...[
            const SectionHead('جرّب أن تبحث عن'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in _try)
                  Pulse(
                    child: ActionChip(
                      label: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      shape: const StadiumBorder(),
                      side: BorderSide.none,
                      backgroundColor: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
                      onPressed: () {
                        _ctl.text = t;
                        setState(() => _q = t);
                      },
                    ),
                  ),
              ]),
            ),
            const SectionHead('الأقسام'),
            RowsCard(indent: 66, children: [
              for (final c in lib.cats)
                InkWell(
                  onTap: () => push(context, CatPage(c)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    child: Row(children: [
                      IconSquare(lookOf(c).$1, color: lookOf(c).$2, size: 34),
                      const SizedBox(width: 14),
                      Expanded(child: Text(c, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                      Text('${lib.byCat[c]?.length ?? 0}', style: TextStyle(fontSize: 14, color: mutedOf(context))),
                      const SizedBox(width: 6),
                      Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context)),
                    ]),
                  ),
                ),
            ]),
          ] else ...[
            Pills<int>(scroll: true, values: const [0, 1, 2, 3, 4, 5], selected: _kind, label: (i) => _kinds[i], onChanged: (i) => setState(() => _kind = i)),
            if (nothing)
              Padding(
                padding: const EdgeInsets.only(top: 50),
                child: Nothing(CupertinoIcons.search, lib.allRead ? 'لم نجد شيئًا بهذه الكلمات.\nجرّب كلمة أقصر أو اسم الكتاب.' : 'لم نجد في أسماء الكتب.\nيُبحث الآن في أسماء المقاطع…'),
              ),
            if ((_kind == 0 || _kind == 1) && kitabs.isNotEmpty) ...[
              SectionHead('الكتب (${kitabs.length})'),
              RowsCard(children: [for (final b in kitabs.take(_kind == 1 ? 150 : 6)) BookTile(b)]),
            ],
            if ((_kind == 0 || _kind == 2) && sets.isNotEmpty) ...[
              SectionHead('$kSets (${sets.length})'),
              RowsCard(children: [for (final b in sets.take(_kind == 2 ? 150 : 6)) BookTile(b)]),
            ],
            if ((_kind == 0 || _kind == 3) && authors.isNotEmpty) ...[
              const SectionHead('المشايخ'),
              RowsCard(indent: 75, children: [for (final a in authors) AuthorTile(a)]),
            ],
            if ((_kind == 0 || _kind == 4) && cats.isNotEmpty) ...[
              const SectionHead('الأقسام'),
              RowsCard(indent: 66, children: [
                for (final c in cats)
                  InkWell(
                    onTap: () => push(context, CatPage(c)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                      child: Row(children: [
                        IconSquare(lookOf(c).$1, color: lookOf(c).$2, size: 34),
                        const SizedBox(width: 14),
                        Expanded(child: Text(c, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                        Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context)),
                      ]),
                    ),
                  ),
              ]),
            ],
            if ((_kind == 0 || _kind == 5) && chapters.isNotEmpty) ...[
              SectionHead(more ? 'المقاطع (أول ${chapters.length})' : 'المقاطع (${chapters.length})'),
              RowsCard(indent: 62, children: [for (final (b, c) in chapters) _Hit(b, c)]),
            ],
            if (_kind == 5 && !lib.allRead)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: toneOf(context)))),
              ),
          ],
        ],
      ),
    );
  }
}

/// A recording found by its name: a touch plays it, the arrow opens its book.
class _Hit extends StatelessWidget {
  final Book b;
  final Chapter c;
  const _Hit(this.b, this.c);
  @override
  Widget build(BuildContext context) {
    final heard = Store.I.heard.contains(c.key);
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        playBook(context, b, at: c.i);
      },
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: lookOf(b.cat).$2, borderRadius: BorderRadius.circular(10)),
            child: Icon(heard ? CupertinoIcons.checkmark_alt : CupertinoIcons.play_fill, size: 16, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.45)),
              const SizedBox(height: 2),
              Text('${b.title} · ${shortName(b.who)}${c.secs > 0 ? ' · ${span(c.secs)}' : ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.3, color: mutedOf(context))),
            ]),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'صفحة الكتاب',
            icon: Icon(CupertinoIcons.chevron_left, size: 17, color: mutedOf(context)),
            onPressed: () => push(context, BookPage(b)),
          ),
        ]),
      ),
    );
  }
}
