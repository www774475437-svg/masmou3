import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/catalog.dart';
import '../services/downloads.dart';
import '../services/player.dart';
import '../services/store.dart';
import 'explore.dart';
import 'kit.dart';
import 'parts.dart';

/// The page of one book: its cover and what it is, the button that goes on from where he stopped,
/// and under it every recording with how far he is in each.
class BookPage extends StatefulWidget {
  final Book b;
  const BookPage(this.b, {super.key});
  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  List<Chapter>? _ch;
  bool _failed = false;
  int _tab = 0;
  String _q = '';
  bool _searching = false;
  bool _newestFirst = false;
  final _find = TextEditingController();

  Book get b => widget.b;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final ch = await Library.I.chaptersOf(b);
      if (mounted) setState(() => _ch = ch);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Store.I, Downloads.I, Player.I]),
      builder: (context, _) {
        final fav = Store.I.favs.contains(b.id);
        final marks = Store.I.marksOfBook(b.id);
        final all = _ch;
        var list = all ?? const <Chapter>[];
        if (_q.isNotEmpty) {
          final q = norm(_q);
          list = list.where((c) => norm(c.title).contains(q) || '${c.i + 1}' == _q.trim()).toList();
        }
        if (_newestFirst) list = list.reversed.toList();
        return Scaffold(
          appBar: AppBar(
            title: const SizedBox.shrink(),
            actions: [
              TopAction(fav ? CupertinoIcons.star_fill : CupertinoIcons.star,
                  tip: 'المفضلة', color: fav ? kGold : null, onTap: () => toast(context, Store.I.toggleFav(b.id) ? 'أُضيف إلى المفضلة' : 'أُزيل من المفضلة')),
              Builder(
                builder: (bctx) => TopAction(CupertinoIcons.ellipsis, tip: 'المزيد', onTap: () {
                  final box = bctx.findRenderObject() as RenderBox;
                  bookMenu(context, box.localToGlobal(box.size.center(Offset.zero)), b);
                }),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: CustomScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(child: _head(context)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
                  child: LensTabs(
                    items: ['المقاطع (${b.n})', marks.isEmpty ? 'العلامات' : 'العلامات (${marks.length})'],
                    selected: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ),
              ),
              if (_tab == 1) ...[
                if (marks.isEmpty)
                  const SliverToBoxAdapter(
                      child: Padding(
                    padding: EdgeInsets.only(top: 30),
                    child: Nothing(CupertinoIcons.bookmark, 'لا علامات في هذا الكتاب بعد.\nوأنت تستمع، اضغط «علامة» لتحفظ الدقيقة مع لون وتعليق.'),
                  ))
                else ...[
                  const SliverToBoxAdapter(child: SizedBox(height: 10)),
                  SliverList.builder(itemCount: marks.length, itemBuilder: (_, i) => MarkCard(marks[i], showBook: false)),
                ],
              ] else if (all == null)
                SliverToBoxAdapter(child: SizedBox(height: 220, child: Waiting(failed: _failed, onRetry: _load)))
              else ...[
                if (!Store.I.closed.contains('hint_rows'))
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: HintCard(
                        icon: CupertinoIcons.lightbulb,
                        text: 'تلميحة: اضغط مطوّلًا على أي مقطع لتنزيله أو لتعليمه مسموعًا. وأثناء الاستماع اضغط «علامة» لتحفظ الدقيقة مع لون وتعليق.',
                        onClose: () => Store.I.closeHint('hint_rows'),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(child: _tools(context, all)),
                if (list.isEmpty)
                  const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 30), child: Nothing(CupertinoIcons.search, 'لا مقطع بهذه الكلمات.')))
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: DecoratedSliver(
                      decoration: BoxDecoration(color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white, borderRadius: BorderRadius.circular(26)),
                      sliver: SliverList.builder(
                        itemCount: list.length,
                        itemBuilder: (_, i) => _ChapterRow(b: b, c: list[i], all: all, first: i == 0),
                      ),
                    ),
                  ),
              ],
              SliverToBoxAdapter(child: SizedBox(height: barRoom(context) + 150)),
            ],
          ),
        );
      },
    );
  }

  Widget _head(BuildContext context) {
    final p = Store.I.progress(b);
    final done = Store.I.finished(b);
    final last = Store.I.lastOf(b.id);
    final started = last != null || (Store.I.done[b.id] ?? 0) > 0;
    final playingThis = Player.I.book?.id == b.id;
    final kept = Downloads.I.countOf(b.id);
    final coming = Downloads.I.busyWith(b.id);
    final (icon, color) = lookOf(b.cat);
    return Column(children: [
      const SizedBox(height: 4),
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark(context) ? 0.5 : 0.22), blurRadius: 28, offset: const Offset(0, 14))],
        ),
        child: BookCover(b, width: 156),
      ),
      const SizedBox(height: 20),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.45)),
      ),
      const SizedBox(height: 4),
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          final a = Library.I.authors.where((x) => x.name == b.who).toList();
          if (a.isNotEmpty) push(context, AuthorPage(a.first));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(b.who, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: toneOf(context), height: 1.5)),
        ),
      ),
      if (b.matn.isNotEmpty) Text('أصل الكتاب: ${b.matn}', style: TextStyle(fontSize: 13.5, color: mutedOf(context), height: 1.6)),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          _Fact(CupertinoIcons.waveform, '${b.n}', b.n > 10 ? 'مقطعًا' : 'مقاطع'),
          const SizedBox(width: 10),
          _Fact(CupertinoIcons.clock, span(b.secs), 'المدة'),
          const SizedBox(width: 10),
          _Fact(icon, b.cat, 'القسم', tint: color, onTap: () => push(context, CatPage(b.cat))),
        ]),
      ),
      if (started && !done)
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 16, 26, 0),
          child: Row(children: [
            Expanded(child: ProgressLine(p, height: 6)),
            const SizedBox(width: 10),
            Text('${(p * 100).round().clamp(1, 99)}%', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: toneOf(context))),
            const SizedBox(width: 8),
            Text('بقي ${span(((1 - p) * b.secs).round())}', style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
          ]),
        ),
      if (done)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(CupertinoIcons.checkmark_seal_fill, color: kGreen, size: 20),
            const SizedBox(width: 6),
            Text('أتممت سماع هذا الكتاب', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: inkOf(context))),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: SoftButton(
          label: playingThis && Player.I.playing ? 'يُستمع إليه الآن' : (started && !done ? 'تابع الاستماع' : (done ? 'استمع من جديد' : 'ابدأ الاستماع')),
          icon: playingThis && Player.I.playing ? CupertinoIcons.waveform : CupertinoIcons.play_fill,
          onTap: () {
            if (done) {
              playBook(context, b, at: 0, from: 0);
            } else {
              playBook(context, b);
            }
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Row(children: [
          Expanded(
            child: SoftButton(
              soft: true,
              height: 48,
              icon: coming ? CupertinoIcons.xmark : (kept >= b.n && b.n > 0 ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.arrow_down_circle),
              label: coming ? 'إيقاف (${Downloads.I.waitingOf(b.id)})' : (kept >= b.n && b.n > 0 ? 'منزَّل' : (kept > 0 ? 'تنزيل ($kept/${b.n})' : 'تنزيل')),
              onTap: () async {
                if (coming) {
                  Downloads.I.cancelBook(b.id);
                } else if (kept >= b.n && b.n > 0) {
                  if (await confirm(context, 'حذف التنزيل', 'تُحذف مقاطع هذا الكتاب من جوالك (${Downloads.size(Downloads.I.bytesOf(b.id))})، ويبقى الكتاب في التطبيق.', yes: 'حذف', danger: true)) {
                    Downloads.I.removeBook(b.id);
                  }
                } else {
                  downloadBook(context, b);
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Builder(
              builder: (bctx) => SoftButton(
                soft: true,
                height: 48,
                icon: Store.I.inAnyList(b.id) ? CupertinoIcons.text_badge_checkmark : CupertinoIcons.text_badge_plus,
                label: 'قائمة',
                onTap: () {
                  final box = bctx.findRenderObject() as RenderBox;
                  chooseList(context, box.localToGlobal(Offset(box.size.width / 2, 0)), b);
                },
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: SoftButton(soft: true, height: 48, icon: CupertinoIcons.share, label: 'مشاركة', onTap: () => shareBook(b))),
        ]),
      ),
    ]);
  }

  Widget _tools(BuildContext context, List<Chapter> all) {
    final heard = all.where((c) => Store.I.heard.contains(c.key)).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 12, 8),
      child: _searching
          ? Row(children: [
              Expanded(
                child: SearchPill(
                  controller: _find,
                  hint: 'ابحث في مقاطع الكتاب',
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _searching = false;
                  _q = '';
                  _find.clear();
                }),
                child: const Text('إلغاء'),
              ),
            ])
          : Row(children: [
              Expanded(
                child: Text(heard > 0 ? 'سمعت $heard من ${all.length}' : lessonsOf(all.length),
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
              ),
              IconButton(
                tooltip: 'بحث في المقاطع',
                visualDensity: VisualDensity.compact,
                icon: Icon(CupertinoIcons.search, size: 20, color: inkOf(context)),
                onPressed: () => setState(() => _searching = true),
              ),
              IconButton(
                tooltip: _newestFirst ? 'من الأول' : 'من الأخير',
                visualDensity: VisualDensity.compact,
                icon: Icon(_newestFirst ? CupertinoIcons.sort_up : CupertinoIcons.sort_down, size: 21, color: inkOf(context)),
                onPressed: () => setState(() => _newestFirst = !_newestFirst),
              ),
            ]),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String value, label;
  final Color? tint;
  final VoidCallback? onTap;
  const _Fact(this.icon, this.value, this.label, {this.tint, this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Column(children: [
                Icon(icon, size: 20, color: tint == null ? toneOf(context) : (isDark(context) ? Color.lerp(tint, Colors.white, 0.45) : tint)),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.3))),
                Text(label, style: TextStyle(fontSize: 11.5, color: mutedOf(context), height: 1.5)),
              ]),
            ),
          ),
        ),
      );
}

/// One recording in the book's list.
class _ChapterRow extends StatelessWidget {
  final Book b;
  final Chapter c;
  final List<Chapter> all;
  final bool first;
  const _ChapterRow({required this.b, required this.c, required this.all, required this.first});

  Future<void> _menu(BuildContext context, Offset at) async {
    final heard = Store.I.heard.contains(c.key);
    final kept = Downloads.I.has(c.key);
    final v = await showGlassMenu<int>(context, at, [
      const MenuItem(1, 'استمع', CupertinoIcons.play_fill),
      const MenuItem(2, 'استمع من أوله', CupertinoIcons.arrow_counterclockwise),
      MenuItem(3, heard ? 'لم أسمعه بعد' : 'سمعته', heard ? CupertinoIcons.circle : CupertinoIcons.checkmark_circle),
      if (Downloads.I.can) MenuItem(4, kept ? 'حذف التنزيل' : 'تنزيل', kept ? CupertinoIcons.trash : CupertinoIcons.arrow_down_circle),
      const MenuItem(5, 'مشاركة', CupertinoIcons.share),
    ]);
    if (v == null || !context.mounted) return;
    switch (v) {
      case 1:
        playBook(context, b, at: c.i);
      case 2:
        playBook(context, b, at: c.i, from: 0);
      case 3:
        heard ? Store.I.unmarkHeard(c) : Store.I.markHeard(c);
      case 4:
        if (kept) {
          Downloads.I.remove(c.key);
        } else {
          Downloads.I.ask(b, [c]);
        }
      case 5:
        Share.share('${c.name}\n${b.title} · ${b.who}\n\nاستمع إليه في تطبيق «مسموع».');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final tone = toneOf(context);
    final p = Player.I;
    final now = p.book?.id == b.id && p.current?.i == c.i;
    final heard = Store.I.heard.contains(c.key);
    final place = now ? p.position.inSeconds : (Store.I.places[c.key] ?? 0);
    final kept = Downloads.I.has(c.key);
    final coming = Downloads.I.busy[c.key];
    final waits = coming == null && Downloads.I.queued(c.key);
    final frac = c.secs > 0 ? (place / c.secs).clamp(0.0, 1.0) : 0.0;
    return Column(children: [
      if (!first) Padding(padding: const EdgeInsetsDirectional.only(start: 62, end: 16), child: Container(height: 0.6, color: dark ? Colors.white12 : const Color(0x1F3C3C43))),
      InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          if (now) {
            p.toggle();
          } else {
            playBook(context, b, at: c.i);
          }
        },
        onLongPress: () {
          final box = context.findRenderObject() as RenderBox;
          _menu(context, box.localToGlobal(box.size.center(Offset.zero)));
        },
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 4, 11),
          child: Row(children: [
            SizedBox(
              width: 38,
              height: 38,
              child: Stack(alignment: Alignment.center, children: [
                if (!heard && frac > 0.01)
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: CircularProgressIndicator(value: frac, strokeWidth: 2.4, backgroundColor: dark ? Colors.white12 : const Color(0x14000000), color: tone),
                  ),
                if (now)
                  Bars(moving: p.playing, color: tone)
                else if (heard)
                  const Icon(CupertinoIcons.checkmark_circle_fill, size: 24, color: kGreen)
                else
                  Text('${c.i + 1}', style: TextStyle(fontSize: c.i >= 999 ? 11 : (c.i >= 99 ? 12.5 : 14.5), fontWeight: FontWeight.w700, color: mutedOf(context))),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: now ? FontWeight.w800 : FontWeight.w600, height: 1.5, color: now ? tone : (heard ? mutedOf(context) : inkOf(context)))),
                const SizedBox(height: 2),
                Row(children: [
                  if (kept) ...[Icon(CupertinoIcons.arrow_down_circle_fill, size: 13, color: tone), const SizedBox(width: 4)],
                  Text(
                    c.secs <= 0 ? '' : (!heard && place > 20 && c.secs - place > 0 ? 'بقي ${span(c.secs - place)}' : span(c.secs)),
                    style: TextStyle(fontSize: 12.3, color: mutedOf(context)),
                  ),
                  if (c.size > 0 && !kept) Text(' · ${Downloads.size(c.size)}', style: TextStyle(fontSize: 12.3, color: mutedOf(context))),
                ]),
              ]),
            ),
            if (coming != null || waits)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Downloads.I.cancel(c.key),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: Stack(alignment: Alignment.center, children: [
                      CircularProgressIndicator(value: coming == null || coming <= 0 ? null : coming, strokeWidth: 2.2, color: tone, backgroundColor: dark ? Colors.white12 : const Color(0x14000000)),
                      Container(width: 7, height: 7, decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(1.5))),
                    ]),
                  ),
                ),
              ),
            Builder(
              builder: (bctx) => IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(CupertinoIcons.ellipsis, size: 19, color: mutedOf(context)),
                onPressed: () {
                  final box = bctx.findRenderObject() as RenderBox;
                  _menu(context, box.localToGlobal(box.size.center(Offset.zero)));
                },
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}
