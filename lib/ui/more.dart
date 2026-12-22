import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/catalog.dart';
import '../services/downloads.dart';
import '../services/player.dart';
import '../services/store.dart';
import 'kit.dart';
import 'pages.dart';
import 'parts.dart';

const kBuild = String.fromEnvironment('BUILD', defaultValue: '1');
const kVersion = '1.0';
const kTelegram = 'https://t.me/alhsaar4';

/// The last page: his numbers, the look, how the player behaves, what is kept, and about the app.
class MoreTab extends StatelessWidget {
  final ScrollController controller;
  const MoreTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Store.I, Downloads.I, Library.I]),
        builder: (context, _) {
          final s = Store.I;
          final top = MediaQuery.of(context).padding.top;
          return ListView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            children: [
              const PageHead(title: 'المزيد'),
              GroupCard(children: [
                GroupTile(
                  icon: CupertinoIcons.chart_bar_alt_fill,
                  title: 'إحصائياتي',
                  subtitle: s.listenSecs < 60 ? 'ما تستمع إليه يُحسب هنا يومًا بيوم' : 'استمعت ${span(s.listenSecs)} · ${s.streak} أيام متتالية',
                  onTap: () => push(context, const StatsPage()),
                ),
              ]),
              GroupCard(title: 'المظهر', children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: LensTabs(items: const ['حسب الجهاز', 'فاتح', 'ليلي'], selected: s.themeMode, onChanged: s.setTheme),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Row(children: [
                    const Expanded(child: Text('لون التطبيق', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16.5))),
                    for (var i = 0; i < kTones.length; i++)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 10),
                        child: Tooltip(
                          message: kTones[i].$1,
                          child: Pulse(
                            low: 0.86,
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                s.setTone(i);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: isDark(context) ? kTones[i].$3 : kTones[i].$2,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: s.tone == i ? inkOf(context) : Colors.transparent, width: 2.2),
                                ),
                                child: s.tone == i ? Icon(CupertinoIcons.checkmark_alt, size: 15, color: isDark(context) ? Colors.black : Colors.white) : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ]),
              GroupCard(title: 'الاستماع', children: [
                _Choice(
                  icon: CupertinoIcons.flag_fill,
                  title: 'الهدف اليومي',
                  value: '${s.goal} د',
                  items: const [5, 10, 15, 20, 30, 45, 60, 90, 120],
                  label: (v) => v < 60 ? '$v دقيقة' : (v == 60 ? 'ساعة' : (v == 90 ? 'ساعة ونصف' : 'ساعتان')),
                  selected: s.goal,
                  onPick: s.setGoal,
                ),
                _Choice(
                  icon: CupertinoIcons.speedometer,
                  title: 'سرعة التشغيل',
                  value: '\u200E${s.speed == s.speed.roundToDouble() ? s.speed.toInt() : s.speed}×',
                  items: const [50, 75, 100, 125, 150, 175, 200, 250, 300],
                  label: (v) => '\u200E${v % 100 == 0 ? v ~/ 100 : v / 100}×',
                  selected: (s.speed * 100).round(),
                  onPick: (v) => Player.I.setSpeed(v / 100),
                ),
                _Choice(
                  icon: CupertinoIcons.gobackward,
                  title: 'زر الرجوع',
                  value: '${s.back} ث',
                  items: const [10, 15, 30],
                  label: (v) => '$v ثانية',
                  selected: s.back,
                  onPick: (v) => s.setJumps(b: v),
                ),
                _Choice(
                  icon: CupertinoIcons.goforward,
                  title: 'زر التقديم',
                  value: '${s.fwd} ث',
                  items: const [10, 15, 30, 60],
                  label: (v) => '$v ثانية',
                  selected: s.fwd,
                  onPick: (v) => s.setJumps(f: v),
                ),
                GroupTile(
                  icon: CupertinoIcons.forward_end_fill,
                  title: 'تشغيل المقطع التالي تلقائيًا',
                  subtitle: 'حين ينتهي مقطع يبدأ الذي بعده',
                  trailing: Switch(value: s.autoNext, onChanged: s.setAutoNext),
                ),
              ]),
              if (Downloads.I.can)
                GroupCard(title: 'التخزين', children: [
                  GroupTile(
                    icon: CupertinoIcons.tray_arrow_down_fill,
                    title: 'التنزيلات',
                    subtitle: Downloads.I.items.isEmpty ? 'لا شيء منزَّل' : '${lessonsOf(Downloads.I.items.length)} · ${Downloads.size(Downloads.I.bytes)}',
                    trailing: Downloads.I.items.isEmpty
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: () async {
                              if (await confirm(context, 'حذف كل التنزيلات', 'تُحذف كل المقاطع المنزَّلة من جوالك (${Downloads.size(Downloads.I.bytes)}).', yes: 'حذف الكل', danger: true)) {
                                Downloads.I.removeAll();
                              }
                            },
                            child: const Text('حذف الكل', style: TextStyle(color: kRed)),
                          ),
                  ),
                ]),
              GroupCard(title: 'النسخ الاحتياطي', children: [
                GroupTile(
                  icon: CupertinoIcons.arrow_up_doc_fill,
                  title: 'حفظ نسخة',
                  subtitle: 'مواضع توقفك وعلاماتك وقوائمك وإحصائياتك في نص واحد تحفظه حيث تشاء',
                  onTap: () => Share.share(s.export(), subject: 'نسخة احتياطية من مسموع'),
                ),
                GroupTile(
                  icon: CupertinoIcons.arrow_down_doc_fill,
                  title: 'استرجاع نسخة',
                  subtitle: 'الصق النص الذي حفظته، في هذا الجوال أو في جوال آخر',
                  onTap: () async {
                    final text = await askText(context, 'استرجاع نسخة', hint: 'الصق هنا نص النسخة', lines: 6);
                    if (text == null || text.isEmpty || !context.mounted) return;
                    if (!await confirm(context, 'استرجاع النسخة', 'تحل هذه النسخة محل ما في التطبيق الآن من مواضع وعلامات وقوائم وإحصائيات.', yes: 'استرجع')) return;
                    final ok = s.restore(text);
                    if (context.mounted) toast(context, ok ? 'استُرجعت النسخة' : 'هذا النص ليس نسخة من «مسموع».', bad: !ok);
                  },
                ),
              ]),
              GroupCard(title: 'التطبيق', children: [
                GroupTile(
                  icon: CupertinoIcons.share,
                  title: 'شارك التطبيق',
                  subtitle: 'الدال على الخير كفاعله',
                  onTap: () => Share.share('تطبيق «مسموع»: مكتبة صوتية لشروح أهل العلم وكتبهم، تستمع وتتابع من حيث توقفت.'),
                ),
                GroupTile(icon: CupertinoIcons.paperplane_fill, title: 'تواصل مع المطوّر', subtitle: 'اقتراح كتاب، أو بلاغ عن خطأ', onTap: () => openLink(context, kTelegram)),
                GroupTile(icon: CupertinoIcons.book_fill, title: 'المصادر', onTap: () => push(context, const SourcesPage())),
                GroupTile(icon: CupertinoIcons.hand_raised_fill, title: 'سياسة الخصوصية', onTap: () => push(context, const PrivacyPage())),
              ]),
              const SizedBox(height: 18),
              Center(child: Text('المطوّر', style: TextStyle(fontSize: 12.5, color: mutedOf(context)))),
              Center(child: Text('أبو عبد الرحمن الأثري', style: TextStyle(fontFamily: 'Ruqaa', fontSize: 22, color: inkOf(context), height: 1.7))),
              const SizedBox(height: 4),
              const _VersionLine(),
              if (Library.I.review)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: GroupCard(title: 'وضع المراجعة', children: [
                    GroupTile(
                      icon: CupertinoIcons.eye_fill,
                      title: 'إظهار المخفي والمشكوك',
                      subtitle: '${Library.I.books.where((b) => b.hidden).length} مخفي · ${Library.I.books.where((b) => b.doubt).length} مشكوك، على هذا الجهاز فقط',
                      trailing: Switch(value: true, onChanged: (_) => Library.I.setReview(false)),
                    ),
                  ]),
                ),
            ],
          );
        },
      );
}

/// The line of the version. Fifteen touches on it open the owner's review mode on this phone.
class _VersionLine extends StatefulWidget {
  const _VersionLine();
  @override
  State<_VersionLine> createState() => _VersionLineState();
}

class _VersionLineState extends State<_VersionLine> {
  int _n = 0;
  DateTime _last = DateTime(2000);
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          final now = DateTime.now();
          _n = now.difference(_last).inSeconds > 3 ? 1 : _n + 1;
          _last = now;
          if (_n >= 15 && !Library.I.review) {
            _n = 0;
            HapticFeedback.mediumImpact();
            Library.I.setReview(true);
            toast(context, 'فُتح وضع المراجعة');
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Center(
            child: ListenableBuilder(
              listenable: Library.I,
              builder: (context, _) => Text('مسموع $kVersion ($kBuild) · ${worksOf(Library.I.books)}', style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
            ),
          ),
        ),
      );
}

/// A row whose value is chosen from a small crystal menu that opens out of it.
class _Choice extends StatelessWidget {
  final IconData icon;
  final String title, value;
  final List<int> items;
  final String Function(int) label;
  final int selected;
  final ValueChanged<int> onPick;
  const _Choice({required this.icon, required this.title, required this.value, required this.items, required this.label, required this.selected, required this.onPick});
  @override
  Widget build(BuildContext context) => Builder(
        builder: (bctx) => GroupTile(
          icon: icon,
          title: title,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(value, style: TextStyle(fontSize: 15.5, color: mutedOf(context), fontWeight: FontWeight.w500)),
            const SizedBox(width: 4),
            Icon(CupertinoIcons.chevron_up_chevron_down, size: 15, color: mutedOf(context)),
          ]),
          onTap: () async {
            final box = bctx.findRenderObject() as RenderBox;
            final at = box.localToGlobal(Offset(uiRtl ? 90 : box.size.width - 90, box.size.height / 2));
            final v = await showGlassMenu<int>(context, at, [for (final x in items) MenuItem(x, label(x), x == selected ? CupertinoIcons.checkmark_alt : null)]);
            if (v != null) onPick(v);
          },
        ),
      );
}
