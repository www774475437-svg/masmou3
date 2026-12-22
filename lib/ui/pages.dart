import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

/// His listening in numbers: today against the goal, the days in a row, and the last days as bars.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int _span = 0; // 0 a week, 1 a month

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final s = Store.I;
          final lib = Library.I;
          final n = _span == 0 ? 7 : 30;
          final today = DateTime.now();
          final days = [for (var i = n - 1; i >= 0; i--) today.subtract(Duration(days: i))];
          final vals = [for (final d in days) (s.days[Store.dayKey(d)] ?? 0)];
          final total = vals.fold<int>(0, (a, b) => a + b);
          final before = [for (var i = 2 * n - 1; i >= n; i--) (s.days[Store.dayKey(today.subtract(Duration(days: i)))] ?? 0)].fold<int>(0, (a, b) => a + b);
          final active = vals.where((v) => v >= 60).length;
          final finished = lib.books.where(s.finished).length;
          final begun = lib.books.where((b) => s.progress(b) > 0 && !s.finished(b)).length;
          final goalDays = vals.where((v) => v >= s.goal * 60).length;
          return Scaffold(
            appBar: AppBar(title: const Text('إحصائياتي')),
            body: ListView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 150),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    _Stat(CupertinoIcons.clock_fill, const Color(0xFF007AFF), span(s.listenSecs), 'مجموع الاستماع'),
                    const SizedBox(width: 12),
                    _Stat(CupertinoIcons.flame_fill, const Color(0xFFFF9500), '${s.streak}', 'أيام متتالية'),
                  ]),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    _Stat(CupertinoIcons.checkmark_seal_fill, const Color(0xFF34C759), '$finished', 'كتب أتممتها'),
                    const SizedBox(width: 12),
                    _Stat(CupertinoIcons.book_fill, const Color(0xFF5856D6), '$begun', 'كتب قيد الاستماع'),
                  ]),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    _Stat(CupertinoIcons.waveform, const Color(0xFF30B0C7), '${s.heard.length}', 'مقاطع سمعتها'),
                    const SizedBox(width: 12),
                    _Stat(CupertinoIcons.bookmark_fill, const Color(0xFFFFB300), '${s.marks.length}', 'علاماتي'),
                  ]),
                ),
                const SectionHead('الاستماع يومًا بيوم'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: LensTabs(items: const ['آخر 7 أيام', 'آخر 30 يومًا'], selected: _span, onChanged: (i) => setState(() => _span = i)),
                ),
                Sheet(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(span(total), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2)),
                      const SizedBox(width: 10),
                      if (before > 0 || total > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(total >= before ? CupertinoIcons.arrow_up_right : CupertinoIcons.arrow_down_right, size: 14, color: total >= before ? kGreen : mutedOf(context)),
                            const SizedBox(width: 3),
                            Text(before == 0 ? 'بداية طيبة' : '${((total - before).abs() * 100 / before).round()}% عن الفترة السابقة',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: total >= before ? kGreen : mutedOf(context))),
                          ]),
                        ),
                    ]),
                    const SizedBox(height: 4),
                    Text('استمعت في $active من $n يومًا · بلغت هدفك في $goalDays', style: TextStyle(fontSize: 12.8, color: mutedOf(context))),
                    const SizedBox(height: 18),
                    SizedBox(height: 150, child: _Bars(days: days, vals: vals, goal: s.goal * 60)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Container(width: 16, height: 1.2, color: isDark(context) ? Colors.white38 : const Color(0x40000000)),
                      const SizedBox(width: 6),
                      Text('الخط هو هدفك اليومي: ${s.goal} د', style: TextStyle(fontSize: 11.5, color: mutedOf(context))),
                    ]),
                  ]),
                ),
                const SectionHead('أرقام أخرى'),
                GroupCard(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                  _Line('أطول سلسلة أيام', '${s.bestStreak}'),
                  _Line('أيام استمعت فيها', '${s.activeDays}'),
                  _Line('متوسط يوم الاستماع', s.activeDays == 0 ? '0 د' : span((s.listenSecs / s.activeDays).round())),
                  _Line('الكتب في المفضلة', '${s.favs.length}'),
                  _Line('بدأت استعمال التطبيق', _date(DateTime.fromMillisecondsSinceEpoch(s.firstOpen))),
                ]),
              ],
            ),
          );
        },
      );

  static String _date(DateTime d) => '${d.day} / ${d.month} / ${d.year}';
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value, label;
  const _Stat(this.icon, this.color, this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
          decoration: BoxDecoration(color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white, borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconSquare(icon, color: color, size: 34),
            const SizedBox(height: 12),
            FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(value, maxLines: 1, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2))),
            Text(label, style: TextStyle(fontSize: 12.8, color: mutedOf(context), height: 1.6)),
          ]),
        ),
      );
}

class _Line extends StatelessWidget {
  final String label, value;
  const _Line(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500))),
          Text(value, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: mutedOf(context))),
        ]),
      );
}

/// The days as bars, with a faint line at the day's goal.
class _Bars extends StatelessWidget {
  final List<DateTime> days;
  final List<int> vals;
  final int goal;
  const _Bars({required this.days, required this.vals, required this.goal});
  static const _names = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح']; // Monday first, as DateTime counts

  @override
  Widget build(BuildContext context) {
    final tone = toneOf(context);
    final dark = isDark(context);
    final top = math.max(goal * 1.25, vals.fold<int>(0, math.max).toDouble()).clamp(60.0, double.infinity);
    final wide = days.length <= 7;
    return LayoutBuilder(builder: (context, c) {
      const labelH = 22.0;
      final h = c.maxHeight - labelH;
      final goalY = h * (1 - goal / top);
      return Stack(children: [
        Positioned(left: 0, right: 0, top: goalY, child: Container(height: 1, color: dark ? Colors.white24 : const Color(0x26000000))),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Tooltip(
                  message: span(vals[i]),
                  child: Container(
                    margin: EdgeInsets.symmetric(horizontal: wide ? 9 : 1.6),
                    height: math.max(vals[i] <= 0 ? 3.0 : 6.0, h * (vals[i] / top).clamp(0.0, 1.0)),
                    decoration: BoxDecoration(
                      color: vals[i] <= 0 ? (dark ? Colors.white12 : const Color(0x14000000)) : (vals[i] >= goal ? tone : tone.withValues(alpha: 0.45)),
                      borderRadius: BorderRadius.circular(wide ? 7 : 3),
                    ),
                  ),
                ),
                SizedBox(
                  height: labelH,
                  child: Center(
                    child: wide
                        ? Text(_names[days[i].weekday - 1], style: TextStyle(fontSize: 12, fontWeight: i == days.length - 1 ? FontWeight.w800 : FontWeight.w500, color: i == days.length - 1 ? tone : mutedOf(context)))
                        : ((days[i].day == 1 || i == 0 || i == days.length - 1 || days[i].day % 10 == 0)
                            ? Text('${days[i].day}', style: TextStyle(fontSize: 10, color: mutedOf(context)))
                            : const SizedBox.shrink()),
                  ),
                ),
              ]),
            ),
        ]),
      ]);
    });
  }
}

class _Doc extends StatelessWidget {
  final String title;
  final List<(String, String)> parts;
  const _Doc(this.title, this.parts);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(0, 6, 0, barRoom(context) + 150),
          children: [
            for (final p in parts)
              Sheet(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.$1, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: toneOf(context))),
                  const SizedBox(height: 8),
                  Text(p.$2, style: const TextStyle(fontSize: 15, height: 1.9, fontWeight: FontWeight.w500)),
                ]),
              ),
          ],
        ),
      );
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext context) => const _Doc('سياسة الخصوصية', [
        ('لا حساب ولا تسجيل', 'يعمل التطبيق بلا حساب. لا نطلب اسمك ولا بريدك ولا رقمك، ولا نجمع عنك شيئًا.'),
        ('ما يُحفظ يبقى في جوالك', 'موضع توقفك في كل كتاب، وعلاماتك وتعليقاتك، وقوائمك، وإحصائيات استماعك، والمقاطع التي تنزّلها: كلها محفوظة في جوالك وحده، ولا تُرسل إلى أي خادم.'),
        ('الاتصال بالشبكة', 'يتصل التطبيق بالشبكة لأمرين فقط: تشغيل المقاطع أو تنزيلها من موضع نشرها، وجلب قائمة الكتب المحدَّثة. لا إعلانات في التطبيق ولا أدوات تتبّع.'),
        ('الأذونات', 'لا يطلب التطبيق إذن الموقع ولا الكاميرا ولا الميكروفون ولا جهات الاتصال. يشتغل الصوت والشاشة مطفأة لتكمل الاستماع فقط.'),
        ('التواصل', 'لأي سؤال عن الخصوصية راسل المطوّر من «تواصل مع المطوّر» في صفحة «المزيد».'),
      ]);
}

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key});
  @override
  Widget build(BuildContext context) => const _Doc('المصادر', [
        ('التسجيلات', 'الشروح والدروس في التطبيق تسجيلات لأصحابها من أهل العلم، منشورة للعموم على «أرشيف الإنترنت» (archive.org)، ويشغّلها التطبيق من موضع نشرها كما هي، بلا تعديل ولا اقتطاع.'),
        ('أسماء المقاطع', 'أسماء المقاطع وترتيبها مأخوذة من بيانات النشر نفسها، مع تنظيف يسير لتُقرأ بوضوح. ما لم يكن له اسم سُمّي برقم شريطه.'),
        ('التطبيق مجاني', 'التطبيق لنشر العلم، بلا إعلانات ولا مقابل للاستماع.'),
        ('تصحيح أو إضافة', 'إن وجدت خطأ في اسم كتاب أو مقطع، أو أردت اقتراح كتاب مسموع يُضاف، فراسل المطوّر من «تواصل مع المطوّر».'),
      ]);
}
