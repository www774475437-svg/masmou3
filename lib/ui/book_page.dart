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
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Store.I, Downloads.I, Player.I]),
      builder: (context, _) {
        final fav = Store.I.favs.contains(b.id);
        final marks = Store.I.marksOfBook(b.id);
        final all = _ch;
        // the few recordings around where he stands; the whole list opens in its own sheet
        final at = ((Store.I.lastOf(b.id)?['c'] as num?)?.toInt() ?? 0).clamp(0, all == null || all.isEmpty ? 0 : all.length - 1);
        final from = all == null ? 0 : (at - 1).clamp(0, (all.length - 5).clamp(0, all.length));
        final few = all?.skip(from).take(5).toList() ?? const <Chapter>[];
        final like = Library.I.like(b);
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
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
          body: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.only(bottom: barRoom(context) + 150),
            children: [
              _head(context),
              if (b.n > 1) ...[
                SectionHead('الفصول', onAll: all == null ? null : () => showChapters(context, b)),
                if (all == null)
                  SizedBox(height: 180, child: Waiting(failed: _failed, onRetry: _load))
                else
                  Sheet(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (var i = 0; i < few.length; i++) _ChapterRow(b: b, c: few[i], first: i == 0, onPlay: (c) => playBook(context, b, at: c.i)),
                      if (all.length > 5) ...[
                        Padding(padding: const EdgeInsetsDirectional.only(start: 16, end: 16), child: Container(height: 0.6, color: isDark(context) ? Colors.white12 : const Color(0x1F3C3C43))),
                        InkWell(
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                          onTap: () => showChapters(context, b),
                          child: SizedBox(
                            height: 50,
                            child: Center(child: Text('كل الفصول (${all.length})', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: toneOf(context)))),
                          ),
                        ),
                      ],
                    ]),
                  ),
              ],
              if (marks.isNotEmpty) ...[
                SectionHead('علاماتي (${marks.length})'),
                for (final m in marks) MarkCard(m, showBook: false),
              ],
              const SectionHead('التصنيفات'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in {subjectOf(b), b.cat})
                    Pulse(
                      child: ActionChip(
                        avatar: Icon(lookOf(c).$1, size: 17, color: isDark(context) ? Color.lerp(lookOf(c).$2, Colors.white, 0.5) : lookOf(c).$2),
                        label: Text(c, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        shape: const StadiumBorder(),
                        side: BorderSide.none,
                        backgroundColor: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
                        onPressed: () => push(context, CatPage(c)),
                      ),
                    ),
                ]),
              ),
              if (like.isNotEmpty) ...[
                SectionHead(b.series ? 'سلاسل مشابهة' : 'كتب مشابهة'),
                Shelf(like),
              ],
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
    final dark = isDark(context);
    final ground = Theme.of(context).scaffoldBackgroundColor;
    final whole = kept >= b.n && b.n > 0;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.62], colors: [Color.lerp(ground, clothOf(b), dark ? 0.62 : 0.34)!, ground]),
      ),
      child: Column(children: [
      SizedBox(height: MediaQuery.of(context).padding.top + kToolbarHeight + 4),
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.55 : 0.28), blurRadius: 30, offset: const Offset(0, 16))],
        ),
        child: BookCover(b, width: 172),
      ),
      const SizedBox(height: 22),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.4)),
      ),
      const SizedBox(height: 4),
      Text('${b.n > 1 ? '${lessonsOf(b.n)} · ' : ''}${span(b.secs)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context), height: 1.6)),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Person(b.read ? 'المؤلف' : 'الشيخ', b.who, onTap: () {
              final a = Library.I.authors.where((x) => x.name == b.who).firstOrNull;
              if (a != null) push(context, AuthorPage(a));
            }),
            if (b.reader.isNotEmpty) ...[
              const SizedBox(width: 10),
              _Person('القارئ', b.reader, onTap: () {
                final a = Library.I.readers.where((x) => x.name == b.reader).firstOrNull;
                if (a != null) push(context, AuthorPage(a));
              }),
            ] else if (b.matn.isNotEmpty) ...[
              const SizedBox(width: 10),
              _Person('أصل الكتاب', b.matn),
            ],
          ]),
        ),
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
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Row(children: [
          if (b.n > 1) _Do(CupertinoIcons.list_bullet, 'الفصول', (_) => showChapters(context, b)),
          if (Downloads.I.can)
            _Do(
              coming ? CupertinoIcons.xmark : (whole ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.arrow_down_circle),
              coming ? 'إيقاف (${Downloads.I.waitingOf(b.id)})' : (whole ? 'منزَّل' : (kept > 0 ? '$kept/${b.n}' : 'تنزيل')),
              (_) async {
                if (coming) {
                  Downloads.I.cancelBook(b.id);
                } else if (whole) {
                  if (await confirm(context, 'حذف التنزيل', 'تُحذف مقاطع هذا الكتاب من جوالك (${Downloads.size(Downloads.I.bytesOf(b.id))})، ويبقى الكتاب في التطبيق.', yes: 'حذف', danger: true)) {
                    Downloads.I.removeBook(b.id);
                  }
                } else {
                  downloadBook(context, b);
                }
              },
              on: whole,
            ),
          _Do(Store.I.inAnyList(b.id) ? CupertinoIcons.text_badge_checkmark : CupertinoIcons.text_badge_plus, 'قائمة', (at) => chooseList(context, at, b), on: Store.I.inAnyList(b.id)),
          _Do(CupertinoIcons.share, 'مشاركة', (_) => shareBook(b)),
        ]),
      ),
    ]));
  }
}

/// One of the things to do with a book: an icon over its name.
class _Do extends StatelessWidget {
  final IconData icon;
  final String label;
  final void Function(Offset at) act;
  final bool on;
  const _Do(this.icon, this.label, this.act, {this.on = false});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Pulse(
            child: Material(
              color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  HapticFeedback.selectionClick();
                  final box = context.findRenderObject() as RenderBox;
                  act(box.localToGlobal(Offset(box.size.width / 2, 0)));
                },
                child: SizedBox(
                  height: 62,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, size: 22, color: on ? kGreen : toneOf(context)),
                    const SizedBox(height: 5),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 12.3, fontWeight: FontWeight.w700))),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The man of the book, under what he did for it.
class _Person extends StatelessWidget {
  final String label, name;
  final VoidCallback? onTap;
  const _Person(this.label, this.name, {this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(label, style: TextStyle(fontSize: 12, color: mutedOf(context), height: 1.4)),
                const SizedBox(height: 2),
                Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.8, fontWeight: FontWeight.w800, height: 1.4, color: onTap == null ? inkOf(context) : toneOf(context))),
              ]),
            ),
          ),
        ),
      );
}

/// Every recording of a book, in a sheet over any page.
void showChapters(BuildContext context, Book b) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChaptersSheet(b, (c) => playBook(context, b, at: c.i)),
    );

class _ChaptersSheet extends StatefulWidget {
  final Book b;
  final void Function(Chapter c) onPlay;
  const _ChaptersSheet(this.b, this.onPlay);
  @override
  State<_ChaptersSheet> createState() => _ChaptersSheetState();
}

class _ChaptersSheetState extends State<_ChaptersSheet> {
  static const _tall = 80.0;
  final _find = TextEditingController();
  late final _scroll = ScrollController(initialScrollOffset: ((((Store.I.lastOf(widget.b.id)?['c'] as num?) ?? 0) - 2) * _tall).clamp(0.0, double.infinity));
  String _q = '';
  bool _back = false;
  List<Chapter>? _ch;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final ch = await Library.I.chaptersOf(widget.b);
      if (mounted) setState(() => _ch = ch);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _find.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final b = widget.b;
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: Material(
          color: dark ? const Color(0xFF1C1C1E) : Colors.white,
          child: ListenableBuilder(
            listenable: Listenable.merge([Store.I, Downloads.I, Player.I]),
            builder: (context, _) {
              final all = _ch;
              var list = all ?? const <Chapter>[];
              if (_q.trim().isNotEmpty) {
                final q = norm(_q);
                list = list.where((c) => norm(c.title).contains(q) || '${c.i + 1}' == _q.trim()).toList();
              }
              if (_back) list = list.reversed.toList();
              final heard = all == null ? 0 : all.where((c) => Store.I.heard.contains(c.key)).length;
              return Column(children: [
                const SizedBox(height: 10),
                Container(width: 40, height: 5, decoration: BoxDecoration(color: dark ? Colors.white24 : const Color(0x33000000), borderRadius: BorderRadius.circular(3))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 10, 8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.4)),
                        Text(heard > 0 ? 'سمعت $heard من ${b.n}' : '${lessonsOf(b.n)} · ${span(b.secs)}', style: TextStyle(fontSize: 13, color: mutedOf(context))),
                      ]),
                    ),
                    IconButton(
                      tooltip: _back ? 'من الأول' : 'من الأخير',
                      icon: Icon(_back ? CupertinoIcons.sort_up : CupertinoIcons.sort_down, size: 22, color: inkOf(context)),
                      onPressed: () {
                        setState(() => _back = !_back);
                        if (_scroll.hasClients) _scroll.jumpTo(0);
                      },
                    ),
                    IconButton(tooltip: 'إغلاق', icon: Icon(CupertinoIcons.xmark_circle_fill, size: 27, color: mutedOf(context)), onPressed: () => Navigator.of(context).pop()),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: SearchPill(
                      fill: dark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
                      controller: _find,
                      hint: 'ابحث في الفصول، أو اكتب الرقم',
                      onChanged: (v) {
                        setState(() => _q = v);
                        if (_scroll.hasClients) _scroll.jumpTo(0);
                      },
                    ),
                ),
                Expanded(
                  child: all == null
                      ? Waiting(failed: _failed, onRetry: _load)
                      : list.isEmpty
                          ? const Nothing(CupertinoIcons.search, 'لا فصل بهذه الكلمات.')
                          : ListView.builder(
                              controller: _scroll,
                              itemExtent: _tall,
                              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 20),
                              itemCount: list.length,
                              itemBuilder: (_, i) {
                                final c = list[i];
                                final done = Store.I.heard.contains(c.key);
                                return Dismissible(
                                  key: ValueKey(c.key),
                                  confirmDismiss: (_) async {
                                    HapticFeedback.mediumImpact();
                                    done ? Store.I.unmarkHeard(c) : Store.I.markHeard(c);
                                    return false;
                                  },
                                  background: Container(
                                    color: done ? const Color(0xFF8E8E93) : kGreen,
                                    padding: const EdgeInsets.symmetric(horizontal: 26),
                                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                      for (var k = 0; k < 2; k++) Icon(done ? CupertinoIcons.arrow_counterclockwise : CupertinoIcons.checkmark_alt, color: Colors.white),
                                    ]),
                                  ),
                                  child: Center(
                                    child: _ChapterRow(
                                      b: b,
                                      c: c,
                                      first: true,
                                      onPlay: (c) {
                                        Navigator.of(context).pop();
                                        widget.onPlay(c);
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

/// One recording in the book's list.
class _ChapterRow extends StatelessWidget {
  final Book b;
  final Chapter c;
  final void Function(Chapter c) onPlay;
  final bool first;
  const _ChapterRow({required this.b, required this.c, required this.onPlay, required this.first});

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
        onPlay(c);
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
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (!first) Padding(padding: const EdgeInsetsDirectional.only(start: 62, end: 16), child: Container(height: 0.6, color: dark ? Colors.white12 : const Color(0x1F3C3C43))),
      InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          if (now) {
            p.toggle();
          } else {
            onPlay(c);
          }
        },
        onLongPress: () {
          final box = context.findRenderObject() as RenderBox;
          _menu(context, box.localToGlobal(box.size.center(Offset.zero)));
        },
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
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
                    style: TextStyle(fontSize: 15, fontWeight: now ? FontWeight.w800 : FontWeight.w600, height: 1.4, color: now ? tone : (heard ? mutedOf(context) : inkOf(context)))),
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
