import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/catalog.dart';
import '../services/downloads.dart';
import '../services/player.dart';
import '../services/store.dart';
import 'book_page.dart';
import 'kit.dart';
import 'parts.dart';

IconData backIcon(int s) => s == 15 ? CupertinoIcons.gobackward_15 : (s == 30 ? CupertinoIcons.gobackward_30 : CupertinoIcons.gobackward_10);
IconData fwdIcon(int s) => s == 15 ? CupertinoIcons.goforward_15 : (s == 10 ? CupertinoIcons.goforward_10 : (s == 60 ? CupertinoIcons.goforward_60 : CupertinoIcons.goforward_30));

/// The strip above the main bar while a book is open: its cover, the recording's name, a thin line
/// of its progress, a jump back and play or pause. A touch opens the whole player.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Player.I, Store.I, Library.I]),
        builder: (context, _) {
          final p = Player.I;
          final c = p.current;
          final b = p.book;
          if (c == null || b == null) return const _ResumeStrip();
          final tone = toneOf(context);
          final frac = p.duration.inMilliseconds > 0 ? (p.position.inMilliseconds / p.duration.inMilliseconds).clamp(0.0, 1.0) : 0.0;
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Pulse(
              low: 0.98,
              child: Glass(
                radius: 24,
                thick: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => openPlayer(context),
                  child: SizedBox(
                    height: 56,
                    child: Stack(children: [
                      PositionedDirectional(
                        start: 18,
                        end: 18,
                        bottom: 0,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(value: frac, minHeight: 2.5, backgroundColor: Colors.transparent, color: tone),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 2, 0),
                        child: Row(children: [
                          BookCover(b, width: 29),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.4)),
                              Text(p.problem ?? '${b.title} · ${shortName(b.who)}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.8, color: p.problem != null ? kRed : mutedOf(context), height: 1.4)),
                            ]),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'رجوع ${Store.I.back} ثانية',
                            icon: Icon(backIcon(Store.I.back), size: 23, color: inkOf(context)),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              p.jump(-Store.I.back);
                            },
                          ),
                          if (p.waiting)
                            Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: tone)))
                          else
                            IconButton(
                              icon: Icon(p.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 25, color: inkOf(context)),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                p.toggle();
                              },
                            ),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

/// Before anything is played: the book he was last in, one touch from going on.
class _ResumeStrip extends StatelessWidget {
  const _ResumeStrip();
  @override
  Widget build(BuildContext context) {
    final s = Store.I;
    if (s.recent.isEmpty) return const SizedBox.shrink();
    final r = s.recent.first;
    final b = Library.I.byId['${r['b']}'];
    if (b == null || s.finished(b)) return const SizedBox.shrink();
    final frac = s.progress(b);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Pulse(
        low: 0.98,
        child: Glass(
          radius: 24,
          thick: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => playBook(context, b),
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 6, 0),
                child: Row(children: [
                  BookCover(b, width: 29),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.4)),
                      Text('تابع من حيث توقفت · \u2066${(frac * 100).round().clamp(1, 99)}%\u2069', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.8, color: mutedOf(context), height: 1.4)),
                    ]),
                  ),
                  IconButton(
                    icon: Icon(CupertinoIcons.play_fill, size: 25, color: inkOf(context)),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      playBook(context, b);
                    },
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void openPlayer(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _PlayerSheet(),
  );
}

class _PlayerSheet extends StatefulWidget {
  const _PlayerSheet();
  @override
  State<_PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends State<_PlayerSheet> {
  double? _drag;

  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];
  String _speedName(double s) => '\u200E${s == s.roundToDouble() ? '${s.toInt()}' : '$s'}×';

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return ListenableBuilder(
      listenable: Listenable.merge([Player.I, Store.I, Downloads.I]),
      builder: (context, _) {
        final p = Player.I;
        final c = p.current;
        final b = p.book;
        if (c == null || b == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
          });
          return const SizedBox.shrink();
        }
        final tone = toneOf(context);
        final total = p.duration.inSeconds > 0 ? p.duration.inSeconds.toDouble() : c.secs.toDouble();
        final pos = (_drag ?? p.position.inSeconds.toDouble()).clamp(0.0, total <= 0 ? 0.0 : total);
        final fav = Store.I.favs.contains(b.id);
        final kept = Downloads.I.has(c.key);
        final coming = Downloads.I.busy[c.key];
        final waits = coming == null && Downloads.I.queued(c.key);
        final marks = Store.I.marksOf(c);
        final h = MediaQuery.of(context).size.height;
        final small = h < 720;
        return Container(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF0B0B0D) : const Color(0xFFF2F2F7),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
          ),
          padding: EdgeInsets.fromLTRB(22, 10, 22, MediaQuery.of(context).padding.bottom + 16),
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 40, height: 5, decoration: BoxDecoration(color: dark ? Colors.white24 : const Color(0x33000000), borderRadius: BorderRadius.circular(3))),
              const SizedBox(height: 8),
              Row(children: [
                GlassCircle(CupertinoIcons.chevron_down, size: 40, tip: 'إغلاق', onTap: () => Navigator.of(context).pop()),
                Expanded(
                  child: Text('المقطع ${c.i + 1} من ${p.queue.length}',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: mutedOf(context))),
                ),
                GlassCircle(CupertinoIcons.list_bullet, size: 40, tip: 'المقاطع', onTap: () => _chapters(context)),
              ]),
              SizedBox(height: small ? 10 : 20),
              AnimatedScale(
                scale: p.playing ? 1 : 0.92,
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).pop();
                    final nav = Navigator.of(context);
                    nav.push(MaterialPageRoute(builder: (_) => BookPage(b)));
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.55 : 0.24), blurRadius: 34, offset: const Offset(0, 16))],
                    ),
                    child: BookCover(b, width: small ? 128 : 172),
                  ),
                ),
              ),
              SizedBox(height: small ? 14 : 24),
              Text(c.name, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19.5, fontWeight: FontWeight.w800, height: 1.5)),
              const SizedBox(height: 4),
              Text('${b.title} · ${shortName(b.who)}',
                  textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: tone, height: 1.5)),
              if (p.problem != null) ...[
                const SizedBox(height: 10),
                Text(p.problem!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: kRed, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Column(children: [
                  LayoutBuilder(builder: (context, box) {
                    return Stack(alignment: Alignment.center, children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 5,
                          activeTrackColor: tone,
                          inactiveTrackColor: dark ? Colors.white12 : const Color(0x1F000000),
                          thumbColor: tone,
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                        ),
                        child: Slider(
                          value: pos.toDouble(),
                          max: total <= 0 ? 1 : total,
                          onChanged: total <= 0 ? null : (v) => setState(() => _drag = v),
                          onChangeEnd: (v) {
                            p.seek(Duration(seconds: v.round()));
                            setState(() => _drag = null);
                          },
                        ),
                      ),
                      // his marks, as small dots over the line at their minutes
                      if (total > 0)
                        for (final m in marks)
                          Positioned(
                            left: 16 + (box.maxWidth - 32) * ((m['pos'] as num) / total).clamp(0.0, 1.0) - 4,
                            top: 6,
                            child: IgnorePointer(
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: kMarkColors[((m['color'] as num?)?.toInt() ?? 0) % kMarkColors.length],
                                  shape: BoxShape.circle,
                                  border: Border.all(color: dark ? const Color(0xFF0B0B0D) : Colors.white, width: 1.2),
                                ),
                              ),
                            ),
                          ),
                    ]);
                  }),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(clock(pos.round()), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                      Text(total > 0 ? '-${clock((total - pos).round())}' : '', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _Round(CupertinoIcons.backward_end_fill, onTap: p.prev, tip: 'السابق'),
                  _Round(backIcon(Store.I.back), onTap: () => p.jump(-Store.I.back), tip: 'رجوع ${Store.I.back} ثانية'),
                  Pulse(
                    low: 0.9,
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        p.toggle();
                      },
                      child: Container(
                        width: 74,
                        height: 74,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: dark ? [const Color(0xFFFFFFFF), const Color(0xFFE5E5EA)] : [const Color(0xFF2C2C2E), const Color(0xFF1C1C1E)]),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 8))],
                        ),
                        child: p.waiting
                            ? Padding(padding: const EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 2.6, color: dark ? Colors.black : Colors.white))
                            : Icon(p.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, size: 34, color: dark ? Colors.black : Colors.white),
                      ),
                    ),
                  ),
                  _Round(fwdIcon(Store.I.fwd), onTap: () => p.jump(Store.I.fwd), tip: 'تقديم ${Store.I.fwd} ثانية'),
                  _Round(CupertinoIcons.forward_end_fill, onTap: p.hasNext ? p.next : null, tip: 'التالي'),
                ]),
              ),
              if (marks.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: marks.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final m = marks[i];
                      final col = kMarkColors[((m['color'] as num?)?.toInt() ?? 0) % kMarkColors.length];
                      final text = '${m['text'] ?? ''}';
                      return Pulse(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            p.seek(Duration(seconds: (m['pos'] as num).toInt()));
                          },
                          onLongPress: () => writeMark(context, c, (m['pos'] as num).toInt(), old: m),
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 190),
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            decoration: BoxDecoration(color: col.withValues(alpha: dark ? 0.22 : 0.16), borderRadius: BorderRadius.circular(17)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(CupertinoIcons.bookmark_fill, size: 13, color: col),
                              const SizedBox(width: 5),
                              Text(clock((m['pos'] as num).toInt()), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: inkOf(context))),
                              if (text.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: inkOf(context).withValues(alpha: 0.8)))),
                              ],
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Builder(
                  builder: (bctx) => _Chip(
                    icon: CupertinoIcons.speedometer,
                    label: _speedName(Store.I.speed),
                    on: Store.I.speed != 1,
                    onTap: () async {
                      final box = bctx.findRenderObject() as RenderBox;
                      final v = await showGlassMenu<double>(context, box.localToGlobal(Offset(box.size.width / 2, 0)),
                          [for (final x in _speeds) MenuItem(x, _speedName(x), Store.I.speed == x ? CupertinoIcons.checkmark_alt : null)]);
                      if (v != null) p.setSpeed(v);
                    },
                  ),
                ),
                Builder(
                  builder: (bctx) => _Chip(
                    icon: p.sleeping ? CupertinoIcons.moon_fill : CupertinoIcons.moon,
                    label: p.sleepAtEnd ? 'آخر المقطع' : (p.sleepAt == null ? 'مؤقت النوم' : '${(p.sleepAt!.difference(DateTime.now()).inSeconds / 60).ceil()} د'),
                    on: p.sleeping,
                    onTap: () async {
                      final box = bctx.findRenderObject() as RenderBox;
                      final v = await showGlassMenu<int>(context, box.localToGlobal(Offset(box.size.width / 2, 0)), [
                        if (p.sleeping) const MenuItem(0, 'إلغاء المؤقت', CupertinoIcons.xmark),
                        const MenuItem(-1, 'عند نهاية هذا المقطع'),
                        const MenuItem(5, 'بعد 5 دقائق'),
                        const MenuItem(10, 'بعد 10 دقائق'),
                        const MenuItem(15, 'بعد 15 دقيقة'),
                        const MenuItem(30, 'بعد 30 دقيقة'),
                        const MenuItem(45, 'بعد 45 دقيقة'),
                        const MenuItem(60, 'بعد ساعة'),
                      ]);
                      if (v != null) {
                        p.sleepIn(v);
                        if (context.mounted) toast(context, v == 0 ? 'أُلغي المؤقت' : (v < 0 ? 'يتوقف الصوت عند نهاية هذا المقطع' : 'يتوقف الصوت بعد $v دقيقة'));
                      }
                    },
                  ),
                ),
                _Chip(
                  icon: marks.isEmpty ? CupertinoIcons.bookmark : CupertinoIcons.bookmark_fill,
                  label: marks.isEmpty ? 'علامة' : 'علامة (${marks.length})',
                  on: marks.isNotEmpty,
                  onTap: () => writeMark(context, c, p.position.inSeconds),
                ),
                _Chip(
                  icon: CupertinoIcons.repeat_1,
                  label: 'تكرار',
                  on: p.repeat,
                  onTap: () {
                    p.setRepeat(!p.repeat);
                    toast(context, p.repeat ? 'يُعاد هذا المقطع حتى توقفه' : 'أُوقف التكرار');
                  },
                ),
              ]),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _Chip(
                  icon: kept ? CupertinoIcons.checkmark_circle_fill : ((coming != null || waits) ? CupertinoIcons.xmark : CupertinoIcons.arrow_down_circle),
                  label: kept ? 'منزَّل' : (coming != null ? (coming <= 0 ? 'يُنزَّل' : '${(coming * 100).round()}%') : (waits ? 'ينتظر' : 'تنزيل')),
                  on: kept || coming != null || waits,
                  onTap: () async {
                    if (coming != null || waits) {
                      Downloads.I.cancel(c.key);
                    } else if (kept) {
                      if (await confirm(context, 'حذف التنزيل', 'يُحذف هذا المقطع من جوالك، ويبقى في التطبيق.', yes: 'حذف', danger: true)) Downloads.I.remove(c.key);
                    } else if (!Downloads.I.can) {
                      toast(context, 'التنزيل يعمل في تطبيق الجوال.', bad: true);
                    } else {
                      Downloads.I.ask(b, [c]);
                      toast(context, 'بدأ التنزيل');
                    }
                  },
                ),
                _Chip(
                  icon: fav ? CupertinoIcons.star_fill : CupertinoIcons.star,
                  label: 'المفضلة',
                  on: fav,
                  gold: true,
                  onTap: () => toast(context, Store.I.toggleFav(b.id) ? 'أُضيف الكتاب إلى المفضلة' : 'أُزيل من المفضلة'),
                ),
                _Chip(
                  icon: CupertinoIcons.share,
                  label: 'مشاركة',
                  onTap: () => Share.share('${c.name}\n${b.title} · ${b.who}\nعند الدقيقة ${clock(p.position.inSeconds)}\n\nاستمع إليه في تطبيق «مسموع».'),
                ),
                _Chip(
                  icon: CupertinoIcons.stop_fill,
                  label: 'إيقاف',
                  onTap: () {
                    Navigator.of(context).pop();
                    p.close();
                  },
                ),
              ]),
            ]),
          ),
        );
      },
    );
  }

  void _chapters(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _QueueSheet(),
    );
  }
}

/// The recordings of the open book, to move among them without leaving the player.
class _QueueSheet extends StatefulWidget {
  const _QueueSheet();
  @override
  State<_QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends State<_QueueSheet> {
  late final ScrollController _c = ScrollController(initialScrollOffset: ((Player.I.index - 2) * 64.0).clamp(0.0, double.infinity));
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return ListenableBuilder(
      listenable: Listenable.merge([Player.I, Store.I]),
      builder: (context, _) {
        final p = Player.I;
        final b = p.book;
        if (b == null) return const SizedBox.shrink();
        final tone = toneOf(context);
        return FractionallySizedBox(
          heightFactor: 0.82,
          child: Container(
            decoration: BoxDecoration(color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7), borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
            child: Column(children: [
              const SizedBox(height: 10),
              Container(width: 40, height: 5, decoration: BoxDecoration(color: dark ? Colors.white24 : const Color(0x33000000), borderRadius: BorderRadius.circular(3))),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
                child: Row(children: [
                  Expanded(child: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                  Text(lessonsOf(p.queue.length), style: TextStyle(fontSize: 13, color: mutedOf(context))),
                ]),
              ),
              Expanded(
                child: ListView.builder(
                  controller: _c,
                  padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 20),
                  itemExtent: 64,
                  itemCount: p.queue.length,
                  itemBuilder: (_, i) {
                    final c = p.queue[i];
                    final now = i == p.index;
                    final heard = Store.I.heard.contains(c.key);
                    return InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (!now) p.goTo(i, from: heard ? 0 : (Store.I.places[c.key] ?? 0));
                        Navigator.of(context).pop();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(children: [
                          SizedBox(
                            width: 34,
                            child: Center(
                              child: now
                                  ? Bars(moving: p.playing, color: tone)
                                  : (heard
                                      ? const Icon(CupertinoIcons.checkmark_circle_fill, size: 21, color: kGreen)
                                      : Text('${i + 1}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: mutedOf(context)))),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(c.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14.5, height: 1.45, fontWeight: now ? FontWeight.w800 : FontWeight.w600, color: now ? tone : (heard ? mutedOf(context) : inkOf(context)))),
                          ),
                          const SizedBox(width: 8),
                          Text(c.secs > 0 ? span(c.secs) : '', style: TextStyle(fontSize: 12, color: mutedOf(context))),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _Round extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String tip;
  const _Round(this.icon, {required this.onTap, required this.tip});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.35 : 1,
        child: Tooltip(
          message: tip,
          child: Pulse(
            low: 0.88,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap == null
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onTap!();
                    },
              child: SizedBox(width: 54, height: 54, child: Icon(icon, size: 29, color: inkOf(context))),
            ),
          ),
        ),
      );
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool on;
  final bool gold;
  const _Chip({required this.icon, required this.label, required this.onTap, this.on = false, this.gold = false});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final c = on ? toneOf(context) : inkOf(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Pulse(
          child: Material(
            color: dark ? Colors.white.withValues(alpha: 0.09) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: SizedBox(
                height: 58,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 21, color: on && gold ? kGold : c),
                  const SizedBox(height: 4),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
