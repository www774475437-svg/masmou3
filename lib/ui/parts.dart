import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/catalog.dart';
import '../services/downloads.dart';
import '../services/player.dart';
import '../services/store.dart';
import 'book_page.dart';
import 'explore.dart';
import 'kit.dart';

Future<void> openLink(BuildContext c, String url) async {
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && c.mounted) toast(c, 'تعذّر فتح الرابط.', bad: true);
  } catch (_) {
    if (c.mounted) toast(c, 'تعذّر فتح الرابط.', bad: true);
  }
}

void push(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => page));

/// A round crystal button at the top of a page, the same size and look as the way-back button.
class TopAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final String? tip;
  const TopAction(this.icon, {super.key, required this.onTap, this.color, this.tip});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: Center(child: GlassCircle(icon, size: 38, color: color, tip: tip, onTap: onTap)),
      );
}

/// The heading of a group on a main page, with an optional «الكل» beside it.
class SectionHead extends StatelessWidget {
  final String title;
  final VoidCallback? onAll;
  final String all;
  const SectionHead(this.title, {super.key, this.onAll, this.all = 'الكل'});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 14, 8),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.3))),
          if (onAll != null)
            TextButton(
              onPressed: onAll,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(all),
                const SizedBox(width: 2),
                Icon(CupertinoIcons.chevron_left, size: 14, color: toneOf(context)),
              ]),
            ),
        ]),
      );
}

/// A white rounded card, the same on every page.
class Sheet extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final VoidCallback? onTap;
  const Sheet({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.margin = const EdgeInsets.symmetric(horizontal: 16), this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final body = Material(
      color: dark ? const Color(0xFF1C1C1E) : Colors.white,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap!();
              },
              child: Padding(padding: padding, child: child)),
    );
    return Padding(padding: margin, child: onTap == null ? body : Pulse(low: 0.98, child: body));
  }
}

/// A list of rows inside one white card, with thin lines between them.
class RowsCard extends StatelessWidget {
  final List<Widget> children;
  final double indent;
  const RowsCard({super.key, required this.children, this.indent = 84});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: dark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Padding(padding: EdgeInsetsDirectional.only(start: indent, end: 16), child: Container(height: 0.6, color: dark ? Colors.white12 : const Color(0x1F3C3C43))),
            children[i],
          ],
        ]),
      ),
    );
  }
}

/// Shown in the middle of a page while its list comes, or when it could not come.
class Waiting extends StatelessWidget {
  final bool failed;
  final VoidCallback? onRetry;
  final String? words;
  const Waiting({super.key, this.failed = false, this.onRetry, this.words});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: failed
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(CupertinoIcons.wifi_slash, size: 44, color: mutedOf(context)),
                  const SizedBox(height: 14),
                  Text(words ?? 'تأكد من اتصال الشبكة', textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                  if (onRetry != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(width: 170, child: SoftButton(label: 'أعد المحاولة', soft: true, height: 46, onTap: onRetry)),
                  ],
                ])
              : SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6, color: toneOf(context))),
        ),
      );
}

/// A quiet page for a list that has nothing in it yet.
class Nothing extends StatelessWidget {
  final IconData icon;
  final String words;
  const Nothing(this.icon, this.words, {super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 46, color: mutedOf(context).withValues(alpha: 0.7)),
            const SizedBox(height: 14),
            Text(words, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.7, fontWeight: FontWeight.w500, color: mutedOf(context))),
          ]),
        ),
      );
}

/// The small moving bars beside the recording that is playing.
class Bars extends StatefulWidget {
  final bool moving;
  final Color color;
  const Bars({super.key, required this.moving, required this.color});
  @override
  State<Bars> createState() => _BarsState();
}

class _BarsState extends State<Bars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  @override
  void initState() {
    super.initState();
    if (widget.moving) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(Bars o) {
    super.didUpdateWidget(o);
    if (widget.moving && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.moving && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final hs = [0.35 + 0.65 * t, 1 - 0.6 * t, 0.5 + 0.5 * (1 - (t - 0.5).abs() * 2)];
          return SizedBox(
            width: 18,
            height: 18,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final h in hs) Container(width: 4, height: 18 * h, decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(2))),
            ]),
          );
        },
      );
}

// ───────────────────────── the sections and their look ─────────────────────────

/// The sign and the colour of a section; the cover of every book in it takes the same colour.
(IconData, Color) lookOf(String cat) {
  switch (cat) {
    case 'الكتب المقروءة':
      return (CupertinoIcons.headphones, const Color(0xFF7A5A1E));
    case 'العقيدة':
      return (CupertinoIcons.shield_fill, const Color(0xFF1F4E79));
    case 'التفسير':
      return (CupertinoIcons.text_quote, const Color(0xFF1E6B52));
    case 'الحديث':
      return (CupertinoIcons.doc_text_fill, const Color(0xFF7A2E2E));
    case 'الفقه':
      return (CupertinoIcons.square_list_fill, const Color(0xFF6B4A2B));
    case 'أصول الفقه':
      return (CupertinoIcons.arrow_branch, const Color(0xFF4A3B6B));
    case 'علوم القرآن':
      return (CupertinoIcons.book_fill, const Color(0xFF1F6470));
    case 'مصطلح الحديث':
      return (CupertinoIcons.link, const Color(0xFF8A4B1F));
    case 'السيرة والتاريخ':
      return (CupertinoIcons.clock_fill, const Color(0xFF5E5A3A));
    case 'اللغة العربية':
      return (CupertinoIcons.text_alignright, const Color(0xFF6A3D7A));
    case 'الآداب وطلب العلم':
      return (CupertinoIcons.leaf_arrow_circlepath, const Color(0xFF52632E));
    case 'الرقائق والمواعظ':
      return (CupertinoIcons.sun_max_fill, const Color(0xFF7A3B5E));
    case 'الفتاوى واللقاءات':
      return (CupertinoIcons.question_circle_fill, const Color(0xFF3D4B5C));
  }
  return (CupertinoIcons.headphones, const Color(0xFF4A4A4F));
}

/// The cover of a book. The printed book's own cover when there is one; until it comes, and for the
/// rest, a bound cover is drawn: cloth, a tooled gold frame, and the name in a medallion.
class BookCover extends StatelessWidget {
  final Book b;
  final double width;
  const BookCover(this.b, {super.key, this.width = 120});
  @override
  Widget build(BuildContext context) {
    final drawn = _DrawnCover(b, width: width);
    if (b.image.isEmpty) return drawn;
    final h = width * 1.42;
    return ClipRRect(
      borderRadius: BorderRadius.circular(width * 0.06),
      child: SizedBox(
        width: width,
        height: h,
        child: Stack(fit: StackFit.expand, children: [
          drawn,
          if (kIsWeb)
            Image.network(b.image, fit: BoxFit.cover, webHtmlElementStrategy: WebHtmlElementStrategy.prefer, errorBuilder: (_, __, ___) => const SizedBox.shrink())
          else
            CachedNetworkImage(
              imageUrl: b.image,
              fit: BoxFit.cover,
              memCacheWidth: (width * MediaQuery.of(context).devicePixelRatio).round().clamp(80, 480),
              fadeInDuration: const Duration(milliseconds: 220),
              placeholder: (_, __) => const SizedBox.shrink(),
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
        ]),
      ),
    );
  }
}

/// The cloth of a book: every section has a family of deep colours, and a book keeps its own always.
Color clothOf(Book b) {
  final c = lookOf(b.subject.isEmpty ? b.cat : b.subject).$2;
  final n = b.id.codeUnits.fold<int>(7, (a, x) => (a * 31 + x) & 0x3fffffff);
  final h = HSLColor.fromColor(c);
  return h.withHue((h.hue + const [0, -14, 12, 24, -26][n % 5]) % 360).withLightness((h.lightness + const [0.0, -0.05, 0.03, -0.08][(n >> 4) % 4]).clamp(0.12, 0.34)).toColor();
}

class _DrawnCover extends StatelessWidget {
  final Book b;
  final double width;
  const _DrawnCover(this.b, {required this.width});
  @override
  Widget build(BuildContext context) {
    final h = width * 1.42;
    final words = b.title.replaceAllMapped(RegExp(r'\s*\(([^)]+)\)'), (m) => '\n${m[1]}').replaceAll(': ', '\n');
    return ClipRRect(
      borderRadius: BorderRadius.circular(width * 0.06),
      child: CustomPaint(
        size: Size(width, h),
        painter: _Binding(clothOf(b), fine: width > 70),
        child: SizedBox(
          width: width,
          height: h,
          child: Column(children: [
            SizedBox(height: h * 0.2),
            SizedBox(
              height: h * 0.38,
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: width * 0.22, end: width * 0.16),
                child: Center(
                  child: Text(
                    words,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontFamily: 'Ruqaa', fontSize: width * (b.title.length > 34 ? 0.095 : (b.title.length > 18 ? 0.115 : 0.142)), height: 1.45, color: const Color(0xFFFBEFD0)),
                  ),
                ),
              ),
            ),
            SizedBox(height: h * 0.115),
            if (width >= 70)
              Padding(
                padding: EdgeInsetsDirectional.only(start: width * 0.2, end: width * 0.14),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(shortName(b.who),
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: width * 0.085, fontWeight: FontWeight.w700, color: const Color(0xFFE6CF9A), height: 1.3)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Binding extends CustomPainter {
  final Color cloth;
  final bool fine;
  const _Binding(this.cloth, {required this.fine});
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final all = Offset.zero & s;
    canvas.drawRect(all, Paint()..shader = LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color.lerp(cloth, Colors.white, 0.10)!, cloth, Color.lerp(cloth, Colors.black, 0.38)!]).createShader(all));
    // the spine stands on the right, the side an Arabic book is bound on
    final sp = w * 0.085;
    canvas.drawRect(Rect.fromLTWH(w - sp, 0, sp, h), Paint()..color = Colors.black.withValues(alpha: 0.22));
    canvas.drawRect(Rect.fromLTWH(w - sp - w * 0.012, 0, w * 0.012, h), Paint()..color = Colors.white.withValues(alpha: 0.13));
    const gold = Color(0xFFDDBE7A);
    Paint line(double t, [double a = 1]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = t
      ..color = gold.withValues(alpha: a);
    final f = Rect.fromLTRB(w * 0.055, w * 0.055, w - sp - w * 0.055, h - w * 0.055);
    canvas.drawRect(f, line(w * 0.014));
    final g = f.deflate(w * 0.032);
    canvas.drawRect(g, line(w * 0.006, 0.7));
    if (fine) {
      // a chain of small lozenges runs between the two lines
      final p = Paint()..color = gold.withValues(alpha: 0.75);
      final m = f.deflate(w * 0.016), r = w * 0.0085, step = w * 0.046;
      void dot(double x, double y) => canvas.drawPath(
          Path()
            ..moveTo(x, y - r)
            ..lineTo(x + r, y)
            ..lineTo(x, y + r)
            ..lineTo(x - r, y)
            ..close(),
          p);
      final nx = (m.width / step).round(), ny = (m.height / step).round();
      for (var i = 0; i <= nx; i++) {
        dot(m.left + m.width * i / nx, m.top);
        dot(m.left + m.width * i / nx, m.bottom);
      }
      for (var i = 1; i < ny; i++) {
        dot(m.left, m.top + m.height * i / ny);
        dot(m.right, m.top + m.height * i / ny);
      }
    }
    // a quarter flower in each corner
    for (final (cx, cy, a) in [(g.left, g.top, 0.0), (g.right, g.top, math.pi / 2), (g.right, g.bottom, math.pi), (g.left, g.bottom, -math.pi / 2)]) {
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(a);
      for (final (rad, al) in [(0.17, 0.10), (0.12, 0.16)]) {
        final q = Path()
          ..moveTo(0, 0)
          ..lineTo(w * rad, 0)
          ..quadraticBezierTo(w * rad * 0.62, w * rad * 0.14, w * rad * 0.52, w * rad * 0.52)
          ..quadraticBezierTo(w * rad * 0.14, w * rad * 0.62, 0, w * rad)
          ..close();
        canvas.drawPath(q, Paint()..color = gold.withValues(alpha: al));
        canvas.drawPath(q, line(w * 0.006, 0.8));
      }
      canvas.restore();
    }
    // the medallion the name is written in, pointed above and below
    final c = Rect.fromLTRB(g.left + w * 0.045, h * 0.18, g.right - w * 0.045, h * 0.60);
    Path plate(Rect c) {
      final mx = c.center.dx, k = c.height * 0.17;
      return Path()
        ..moveTo(mx, c.top)
        ..cubicTo(mx + w * 0.05, c.top + k * 0.75, c.right - w * 0.13, c.top + k * 0.45, c.right - w * 0.07, c.top + k)
        ..quadraticBezierTo(c.right, c.top + k * 1.25, c.right, c.top + k * 1.9)
        ..lineTo(c.right, c.bottom - k * 1.9)
        ..quadraticBezierTo(c.right, c.bottom - k * 1.25, c.right - w * 0.07, c.bottom - k)
        ..cubicTo(c.right - w * 0.13, c.bottom - k * 0.45, mx + w * 0.05, c.bottom - k * 0.75, mx, c.bottom)
        ..cubicTo(mx - w * 0.05, c.bottom - k * 0.75, c.left + w * 0.13, c.bottom - k * 0.45, c.left + w * 0.07, c.bottom - k)
        ..quadraticBezierTo(c.left, c.bottom - k * 1.25, c.left, c.bottom - k * 1.9)
        ..lineTo(c.left, c.top + k * 1.9)
        ..quadraticBezierTo(c.left, c.top + k * 1.25, c.left + w * 0.07, c.top + k)
        ..cubicTo(c.left + w * 0.13, c.top + k * 0.45, mx - w * 0.05, c.top + k * 0.75, mx, c.top)
        ..close();
    }

    final hsl = HSLColor.fromColor(cloth);
    final inner = (hsl.hue < 30 || hsl.hue > 330) ? const Color(0xFF123B33) : const Color(0xFF5E1A1C);
    canvas.drawPath(plate(c), Paint()..color = inner);
    canvas.drawPath(plate(c), line(w * 0.013));
    canvas.drawPath(plate(c.deflate(w * 0.024)), line(w * 0.005, 0.65));
    // a short rule under the author's name
    canvas.drawLine(Offset(g.center.dx - w * 0.11, h * 0.79), Offset(g.center.dx + w * 0.11, h * 0.79), line(w * 0.006, 0.7));
  }

  @override
  bool shouldRepaint(_Binding o) => o.cloth != cloth || o.fine != fine;
}

/// A cover with its name under it, for the grids and the shelves.
class BookCell extends StatelessWidget {
  final Book b;
  final double width;
  const BookCell(this.b, {super.key, required this.width});
  @override
  Widget build(BuildContext context) {
    final p = Store.I.progress(b);
    final done = Store.I.finished(b);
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
          width: width,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(width * 0.06),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark(context) ? 0.45 : 0.2), blurRadius: 12, offset: const Offset(0, 6))],
              ),
              child: Stack(children: [
                BookCover(b, width: width),
                if (done) const PositionedDirectional(top: 5, end: 5, child: Icon(CupertinoIcons.checkmark_circle_fill, size: 20, color: kGreen)),
              ]),
            ),
            const SizedBox(height: 8),
            if (p > 0.001 && !done) ...[ProgressLine(p, height: 3), const SizedBox(height: 4)],
            Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.4)),
            Text(shortName(b.who), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.8, color: mutedOf(context), height: 1.5)),
            if (b.hidden || b.doubt) ReviewMarks(b),
          ]),
        ),
      ),
    );
  }
}

/// A row of covers that slides sideways.
class Shelf extends StatelessWidget {
  final List<Book> books;
  const Shelf(this.books, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 118 * 1.42 + (Library.I.review ? 108 : 84),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: books.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (_, i) => BookCell(books[i], width: 118),
        ),
      );
}

/// Covers in rows of three (more on a wide screen), each built only when it is reached.
class BookGrid extends StatelessWidget {
  final List<Book> books;
  const BookGrid(this.books, {super.key});
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(builder: (context, c) {
        const gap = 14.0, side = 16.0;
        final n = (c.crossAxisExtent / 128).floor().clamp(3, 6);
        final w = (c.crossAxisExtent - side * 2 - gap * (n - 1)) / n;
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: side),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: n, crossAxisSpacing: gap, mainAxisSpacing: 16, mainAxisExtent: w * 1.42 + (Library.I.review ? 104 : 76)),
            itemCount: books.length,
            itemBuilder: (_, i) => BookCell(books[i], width: w),
          ),
        );
      });
}

/// «ابن عثيمين» from «محمد بن صالح العثيمين»: the name people know him by.
String shortName(String who) {
  const known = {
    'محمد بن صالح العثيمين': 'ابن عثيمين',
    'عبد العزيز بن باز': 'ابن باز',
    'محمد ناصر الدين الألباني': 'الألباني',
    'صالح بن فوزان الفوزان': 'الفوزان',
  };
  return Library.I.short[who] ?? known[who] ?? who;
}

/// The thin line of how much of a book was heard.
class ProgressLine extends StatelessWidget {
  final double value;
  final double height;
  const ProgressLine(this.value, {super.key, this.height = 4});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: height,
          backgroundColor: isDark(context) ? Colors.white12 : const Color(0x14000000),
          color: toneOf(context),
        ),
      );
}

/// One book in a list: its cover, its name, whose it is, and how far he is in it.
class BookTile extends StatelessWidget {
  final Book b;
  final Widget? trailing;
  final bool showProgress;
  const BookTile(this.b, {super.key, this.trailing, this.showProgress = true});
  @override
  Widget build(BuildContext context) {
    final p = Store.I.progress(b);
    final done = Store.I.finished(b);
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        push(context, BookPage(b));
      },
      onLongPress: () => bookMenu(context, null, b),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(children: [
          BookCover(b, width: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.45)),
              const SizedBox(height: 2),
              Text(b.who, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: toneOf(context), height: 1.5)),
              const SizedBox(height: 2),
              if (b.hidden || b.doubt) Padding(padding: const EdgeInsets.only(bottom: 3), child: ReviewMarks(b)),
              if (done)
                Row(children: [
                  const Icon(CupertinoIcons.checkmark_circle_fill, size: 14, color: kGreen),
                  const SizedBox(width: 4),
                  Text('تم سماعه', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: mutedOf(context))),
                ])
              else if (showProgress && p > 0.001)
                Row(children: [
                  Expanded(child: ProgressLine(p)),
                  const SizedBox(width: 8),
                  Text('${(p * 100).round().clamp(1, 99)}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: mutedOf(context))),
                ])
              else
                Text(b.reader.isEmpty ? '${lessonsOf(b.n)} · ${hoursOf(b.secs)}' : 'بصوت ${b.reader} · ${hoursOf(b.secs)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
            ]),
          ),
          const SizedBox(width: 6),
          trailing ?? Icon(CupertinoIcons.chevron_left, size: 17, color: mutedOf(context)),
        ]),
      ),
    );
  }
}

/// The marks of the review mode on a book: «مخفي» kept out of sight, «مشكوك» waiting to be checked.
class ReviewMarks extends StatelessWidget {
  final Book b;
  const ReviewMarks(this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    Widget mark(String t, Color c) => Container(
          margin: const EdgeInsetsDirectional.only(end: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
          decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: c, height: 1.5)),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (b.doubt) mark('مشكوك', const Color(0xFFC77700)),
      if (b.hidden) mark('مخفي', const Color(0xFF8E8E93)),
    ]);
  }
}

/// A long list of books in one white card, each row built only when it is scrolled to.
class BookRows extends StatelessWidget {
  final List<Book> books;
  const BookRows(this.books, {super.key});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(color: dark ? const Color(0xFF1C1C1E) : Colors.white, borderRadius: BorderRadius.circular(26)),
        sliver: SliverList.builder(
          itemCount: books.length,
          itemBuilder: (_, i) => Material(
            type: MaterialType.transparency,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (i > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 84, end: 16), child: Container(height: 0.6, color: dark ? Colors.white12 : const Color(0x1F3C3C43))),
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(i == 0 ? 26 : 0), bottom: Radius.circular(i == books.length - 1 ? 26 : 0)),
                child: BookTile(books[i]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The name of a kind above its list, with how many it holds.
class KindHead extends StatelessWidget {
  final String title, count;
  const KindHead(this.title, this.count, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.3))),
          Text(count, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context))),
        ]),
      );
}

const kKitabs = 'شروح الكتب';
const kSets = 'السلاسل والمجموعات';

/// One sheikh in a list.
class AuthorTile extends StatelessWidget {
  final Author a;
  const AuthorTile(this.a, {super.key});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          push(context, AuthorPage(a));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(children: [
            NameCircle(a.name, size: 48),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.45)),
                const SizedBox(height: 3),
                Text('${worksOf(a.books)} · ${hoursOf(a.secs)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.8, color: mutedOf(context))),
              ]),
            ),
            Icon(CupertinoIcons.chevron_left, size: 17, color: mutedOf(context)),
          ]),
        ),
      );
}

// ───────────────────────── playing ─────────────────────────

/// Plays the book: at the recording [at], or where he stopped in it, or from its beginning.
Future<void> playBook(BuildContext c, Book b, {int? at, int? from}) async {
  try {
    final ch = await Library.I.chaptersOf(b);
    if (ch.isEmpty) return;
    var i = at;
    if (i == null) {
      final last = Store.I.lastOf(b.id);
      i = last != null ? (last['c'] as num).toInt() : 0;
      // the last one was heard to its end: the one after it
      if (last != null && Store.I.heard.contains('${b.id}/$i') && i + 1 < ch.length) i = i + 1;
    }
    if (i < 0 || i >= ch.length) i = 0;
    final p = Player.I;
    if (p.book?.id == b.id && p.queue.length == ch.length) {
      if (p.index == i && from == null) {
        if (!p.playing) p.toggle();
      } else {
        p.goTo(i, from: from ?? (Store.I.heard.contains(ch[i].key) ? 0 : (Store.I.places[ch[i].key] ?? 0)));
      }
      return;
    }
    await p.open(b, ch, i, from: from);
  } catch (_) {
    if (c.mounted) toast(c, 'تعذّر فتح الكتاب. تأكد من اتصال الشبكة.', bad: true);
  }
}

void shareBook(Book b) => Share.share('${b.title}\n${b.who}\n${lessonsOf(b.n)} · ${hoursOf(b.secs)}\n\nاستمع إليه في تطبيق «مسموع».');

/// Asks for the whole book to be kept on the phone, after saying how large it is.
Future<void> downloadBook(BuildContext c, Book b) async {
  if (!Downloads.I.can) {
    toast(c, 'التنزيل يعمل في تطبيق الجوال.', bad: true);
    return;
  }
  try {
    final ch = await Library.I.chaptersOf(b);
    final left = ch.where((x) => !Downloads.I.has(x.key)).toList();
    if (left.isEmpty) {
      if (c.mounted) toast(c, 'الكتاب كله منزَّل.');
      return;
    }
    final bytes = left.fold<int>(0, (a, x) => a + x.size);
    if (!c.mounted) return;
    final ok = await confirm(c, 'تنزيل الكتاب', 'يُنزَّل ${lessonsOf(left.length)}${bytes > 0 ? '، حجمها نحو ${Downloads.size(bytes)}' : ''}، مقطعًا بعد مقطع. يمكنك متابعة الاستماع أثناء التنزيل.', yes: 'نزّل');
    if (!ok) return;
    Downloads.I.ask(b, left);
    if (c.mounted) toast(c, 'بدأ التنزيل');
  } catch (_) {
    if (c.mounted) toast(c, 'تعذّر التنزيل. تأكد من اتصال الشبكة.', bad: true);
  }
}

/// A menu of his lists opens out of the button; a touch puts the book in a list or takes it out.
Future<void> chooseList(BuildContext c, Offset? at, Book b) async {
  final names = Store.I.lists.keys.toList();
  final pos = at ?? Offset(MediaQuery.of(c).size.width / 2, MediaQuery.of(c).size.height / 2);
  final v = await showGlassMenu<String>(c, pos, [
    for (final n in names) MenuItem(n, n, Store.I.inList(n, b.id) ? CupertinoIcons.checkmark_alt : CupertinoIcons.text_badge_plus),
    const MenuItem('+', 'قائمة جديدة', CupertinoIcons.plus),
  ]);
  if (v == null || !c.mounted) return;
  if (v == '+') {
    final name = await askText(c, 'قائمة جديدة', hint: 'اسم القائمة');
    if (name == null || name.isEmpty || !c.mounted) return;
    if (!Store.I.addList(name)) {
      toast(c, 'هذا الاسم موجود.', bad: true);
      return;
    }
    Store.I.toggleInList(name, b.id);
    toast(c, 'أُضيف إلى «$name»');
    return;
  }
  final now = Store.I.toggleInList(v, b.id);
  toast(c, now ? 'أُضيف إلى «$v»' : 'أُزيل من «$v»');
}

/// What can be done with a book, from a long touch on it or from its three dots.
Future<void> bookMenu(BuildContext c, Offset? at, Book b) async {
  final pos = at ?? Offset(MediaQuery.of(c).size.width / 2, MediaQuery.of(c).size.height / 2);
  final fav = Store.I.favs.contains(b.id);
  final started = Store.I.lastOf(b.id) != null || (Store.I.done[b.id] ?? 0) > 0;
  final v = await showGlassMenu<int>(c, pos, [
    const MenuItem(1, 'استمع', CupertinoIcons.play_fill),
    MenuItem(2, fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة', fav ? CupertinoIcons.star_slash : CupertinoIcons.star),
    const MenuItem(3, 'إضافة إلى قائمة', CupertinoIcons.text_badge_plus),
    if (Downloads.I.can) const MenuItem(4, 'تنزيل الكتاب', CupertinoIcons.arrow_down_circle),
    const MenuItem(5, 'مشاركة', CupertinoIcons.share),
    if (started) const MenuItem(6, 'البدء من جديد', CupertinoIcons.arrow_counterclockwise),
    if (Store.I.lastOf(b.id) != null) const MenuItem(7, 'إخفاء من السجل', CupertinoIcons.eye_slash),
  ]);
  if (v == null || !c.mounted) return;
  switch (v) {
    case 1:
      playBook(c, b);
    case 2:
      toast(c, Store.I.toggleFav(b.id) ? 'أُضيف إلى المفضلة' : 'أُزيل من المفضلة');
    case 3:
      chooseList(c, pos, b);
    case 4:
      downloadBook(c, b);
    case 5:
      shareBook(b);
    case 6:
      if (await confirm(c, 'البدء من جديد', 'يُمحى ما سمعته من هذا الكتاب وموضع توقفك فيه. علاماتك وتنزيلاتك تبقى.', yes: 'ابدأ من جديد', danger: true)) Store.I.resetBook(b.id);
    case 7:
      Store.I.forgetBook(b.id);
  }
}

// ───────────────────────── marks at a minute ─────────────────────────

/// The colours a mark can take.
const List<Color> kMarkColors = [Color(0xFFFFB300), Color(0xFF34C759), Color(0xFF32ADE6), Color(0xFFFF375F), Color(0xFFAF52DE)];
const List<String> kMarkNames = ['أصفر', 'أخضر', 'أزرق', 'أحمر', 'بنفسجي'];

/// Writes a mark at this second of the recording, or changes one that is there: its colour and a few words.
Future<void> writeMark(BuildContext c, Chapter ch, int pos, {Map<String, dynamic>? old}) async {
  final ctl = TextEditingController(text: old == null ? '' : '${old['text'] ?? ''}');
  var color = old == null ? 0 : ((old['color'] as num?)?.toInt() ?? 0);
  final saved = await showModalBottomSheet<bool>(
    context: c,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final dark = isDark(ctx);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: BoxDecoration(color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7), borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
            padding: EdgeInsets.fromLTRB(20, 10, 20, MediaQuery.of(ctx).padding.bottom + 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: dark ? Colors.white24 : const Color(0x33000000), borderRadius: BorderRadius.circular(3)))),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Text(old == null ? 'علامة جديدة' : 'تعديل العلامة', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: kMarkColors[color].withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
                  child: Text('الدقيقة ${clock(pos)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color.lerp(kMarkColors[color], inkOf(ctx), 0.35))),
                ),
              ]),
              const SizedBox(height: 4),
              Text(ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: mutedOf(ctx))),
              const SizedBox(height: 16),
              Row(children: [
                for (var i = 0; i < kMarkColors.length; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 12),
                    child: Pulse(
                      low: 0.86,
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          set(() => color = i);
                        },
                        child: Tooltip(
                          message: kMarkNames[i],
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: kMarkColors[i],
                              shape: BoxShape.circle,
                              border: Border.all(color: i == color ? inkOf(ctx) : Colors.transparent, width: 2.4),
                            ),
                            child: i == color ? const Icon(CupertinoIcons.checkmark_alt, size: 19, color: Colors.white) : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 16),
              TextField(
                controller: ctl,
                minLines: 2,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                decoration: const InputDecoration(hintText: 'اكتب فائدة أو تعليقًا (اختياري)'),
              ),
              const SizedBox(height: 16),
              SoftButton(label: 'حفظ العلامة', icon: CupertinoIcons.bookmark_fill, onTap: () => Navigator.pop(ctx, true)),
            ]),
          ),
        );
      },
    ),
  );
  if (saved != true) return;
  if (old == null) {
    Store.I.addMark(ch, pos, color, ctl.text);
  } else {
    Store.I.editMark((old['id'] as num).toInt(), text: ctl.text, color: color);
  }
  if (c.mounted) toast(c, old == null ? 'حُفظت العلامة عند ${clock(pos)}' : 'عُدّلت العلامة');
}

/// One mark in a list: its colour, its minute, where it is, and what he wrote.
class MarkCard extends StatelessWidget {
  final Map<String, dynamic> m;
  final bool showBook;
  const MarkCard(this.m, {super.key, this.showBook = true});
  @override
  Widget build(BuildContext context) {
    final b = Library.I.byId['${m['b']}'];
    final color = kMarkColors[((m['color'] as num?)?.toInt() ?? 0) % kMarkColors.length];
    final pos = (m['pos'] as num).toInt();
    final ci = (m['c'] as num).toInt();
    final text = '${m['text'] ?? ''}';
    return Sheet(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: EdgeInsets.zero,
      onTap: b == null ? null : () => playBook(context, b, at: ci, from: pos),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 6, color: color),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 4, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                    child: Text(clock(pos), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color.lerp(color, inkOf(context), 0.4))),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${m['t'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                ]),
                if (showBook && b != null) ...[
                  const SizedBox(height: 5),
                  Text('${b.title} · ${shortName(b.who)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: toneOf(context))),
                ],
                if (text.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(text, style: const TextStyle(fontSize: 14.5, height: 1.7, fontWeight: FontWeight.w500)),
                ],
              ]),
            ),
          ),
          Builder(
            builder: (bctx) => IconButton(
              icon: Icon(CupertinoIcons.ellipsis, size: 20, color: mutedOf(context)),
              onPressed: () async {
                final box = bctx.findRenderObject() as RenderBox;
                final v = await showGlassMenu<int>(context, box.localToGlobal(box.size.center(Offset.zero)), [
                  if (b != null) const MenuItem(1, 'استمع من هنا', CupertinoIcons.play_fill),
                  const MenuItem(2, 'تعديل', CupertinoIcons.pencil),
                  const MenuItem(3, 'مشاركة', CupertinoIcons.share),
                  const MenuItem(4, 'حذف', CupertinoIcons.trash, kRed),
                ]);
                if (v == null || !context.mounted) return;
                if (v == 1 && b != null) playBook(context, b, at: ci, from: pos);
                if (v == 2) writeMark(context, Chapter('${m['b']}', ci, '${m['t'] ?? ''}', '', 0, 0), pos, old: m);
                if (v == 3) Share.share('${text.isEmpty ? '' : '$text\n\n'}${m['t'] ?? ''}${b == null ? '' : '\n${b.title} · ${b.who}'}\nعند الدقيقة ${clock(pos)}');
                if (v == 4) Store.I.removeMark((m['id'] as num).toInt());
              },
            ),
          ),
        ]),
      ),
    );
  }
}
