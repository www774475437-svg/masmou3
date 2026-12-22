import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/catalog.dart';
import '../services/downloads.dart';
import '../services/store.dart';
import 'book_page.dart';
import 'kit.dart';
import 'parts.dart';

/// What is his: the books he began, the ones he starred, his lists, what is kept on the phone,
/// and the marks he left.
class LibraryTab extends StatefulWidget {
  final ScrollController controller;
  const LibraryTab({super.key, required this.controller});
  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  int _tab = 0;
  int _state = 0; // the record: all, going on, finished
  int _color = -1; // marks of one colour, or all

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Library.I, Store.I, Downloads.I]),
        builder: (context, _) {
          final top = MediaQuery.of(context).padding.top;
          return ListView(
            controller: widget.controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            children: [
              const PageHead(title: 'مكتبتي'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: LensTabs(items: const ['السجل', 'المفضلة', 'القوائم', 'التنزيلات', 'العلامات'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
              ),
              ...switch (_tab) { 0 => _record(context), 1 => _favs(context), 2 => _lists(context), 3 => _downloads(context), _ => _marks(context) },
            ],
          );
        },
      );

  List<Widget> _record(BuildContext context) {
    final lib = Library.I;
    final s = Store.I;
    final ids = <String>[for (final r in s.recent) '${r['b']}'];
    // a finished book stays in the record even when its last line was pushed out
    for (final k in s.done.keys) {
      if (!ids.contains(k)) ids.add(k);
    }
    var books = [for (final id in ids) if (lib.byId[id] != null) lib.byId[id]!];
    if (_state == 1) books = books.where((b) => !s.finished(b)).toList();
    if (_state == 2) books = books.where(s.finished).toList();
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Pills<int>(scroll: true, values: const [0, 1, 2], selected: _state, label: (i) => const ['الكل', 'قيد الاستماع', 'تم سماعه'][i], onChanged: (i) => setState(() => _state = i)),
      ),
      if (books.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 50), child: Nothing(CupertinoIcons.clock, 'ما تستمع إليه يظهر هنا،\nمع موضع توقفك في كل كتاب.'))
      else
        RowsCard(children: [
          for (final b in books)
            BookTile(b,
                trailing: Builder(
                  builder: (bctx) => IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(CupertinoIcons.ellipsis, size: 19, color: mutedOf(context)),
                    onPressed: () {
                      final box = bctx.findRenderObject() as RenderBox;
                      bookMenu(context, box.localToGlobal(box.size.center(Offset.zero)), b);
                    },
                  ),
                )),
        ]),
    ];
  }

  List<Widget> _favs(BuildContext context) {
    final books = [for (final id in Store.I.favs.toList().reversed) if (Library.I.byId[id] != null) Library.I.byId[id]!];
    if (books.isEmpty) return const [Padding(padding: EdgeInsets.only(top: 60), child: Nothing(CupertinoIcons.star, 'الكتب التي تضع عليها النجمة تجدها هنا.'))];
    return [RowsCard(children: [for (final b in books) BookTile(b)])];
  }

  List<Widget> _lists(BuildContext context) {
    final lists = Store.I.lists;
    return [
      RowsCard(indent: 62, children: [
        for (final name in lists.keys)
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              push(context, ListPage(name));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                IconSquare(name == Store.kLater ? CupertinoIcons.clock_fill : CupertinoIcons.text_badge_checkmark,
                    color: name == Store.kLater ? const Color(0xFFFF9500) : _listTones[name.hashCode.abs() % _listTones.length], size: 34),
                const SizedBox(width: 14),
                Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600))),
                Text('${lists[name]!.length}', style: TextStyle(fontSize: 14.5, color: mutedOf(context))),
                const SizedBox(width: 6),
                Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context)),
              ]),
            ),
          ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: SoftButton(
          soft: true,
          height: 50,
          icon: CupertinoIcons.plus,
          label: 'قائمة جديدة',
          onTap: () async {
            final name = await askText(context, 'قائمة جديدة', hint: 'اسم القائمة، مثل: كتب العقيدة');
            if (name == null || name.isEmpty || !context.mounted) return;
            if (!Store.I.addList(name)) toast(context, 'هذا الاسم موجود.', bad: true);
          },
        ),
      ),
    ];
  }

  List<Widget> _downloads(BuildContext context) {
    final d = Downloads.I;
    final byBook = <String, int>{};
    for (final m in d.items.values) {
      byBook['${m['b']}'] = (byBook['${m['b']}'] ?? 0) + 1;
    }
    final books = [for (final id in byBook.keys) if (Library.I.byId[id] != null) Library.I.byId[id]!];
    final coming = d.busy.length + d.waiting.length;
    if (books.isEmpty && coming == 0) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 60),
          child: Nothing(CupertinoIcons.arrow_down_circle, d.can ? 'ما تنزّله من المقاطع والكتب يظهر هنا،\nوتستمع إليه بلا شبكة.' : 'التنزيل يعمل في تطبيق الجوال.'),
        )
      ];
    }
    return [
      Sheet(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(children: [
          const IconSquare(CupertinoIcons.tray_arrow_down_fill, color: Color(0xFF8E8E93), size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${lessonsOf(d.items.length)} · ${Downloads.size(d.bytes)}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              if (coming > 0) Text('يُنزَّل الآن: بقي $coming', style: TextStyle(fontSize: 12.5, color: toneOf(context), fontWeight: FontWeight.w600, height: 1.6)),
            ]),
          ),
          if (d.items.isNotEmpty)
            TextButton(
              onPressed: () async {
                if (await confirm(context, 'حذف كل التنزيلات', 'تُحذف كل المقاطع المنزَّلة من جوالك (${Downloads.size(d.bytes)}). الكتب تبقى في التطبيق.', yes: 'حذف الكل', danger: true)) d.removeAll();
              },
              child: const Text('حذف الكل', style: TextStyle(color: kRed)),
            ),
        ]),
      ),
      if (books.isNotEmpty)
        RowsCard(children: [
          for (final b in books)
            InkWell(
              onTap: () => push(context, BookPage(b)),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 4, 11),
                child: Row(children: [
                  BookCover(b, width: 54),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.45)),
                      const SizedBox(height: 3),
                      Text('${byBook[b.id]} من ${b.n} · ${Downloads.size(d.bytesOf(b.id))}', style: TextStyle(fontSize: 12.8, color: mutedOf(context))),
                      if (d.busyWith(b.id)) Text('يُنزَّل: بقي ${d.waitingOf(b.id)}', style: TextStyle(fontSize: 12.3, color: toneOf(context), fontWeight: FontWeight.w600, height: 1.6)),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'حذف',
                    icon: Icon(CupertinoIcons.trash, size: 19, color: mutedOf(context)),
                    onPressed: () async {
                      if (await confirm(context, 'حذف التنزيل', 'تُحذف مقاطع «${b.title}» من جوالك، ويبقى الكتاب في التطبيق.', yes: 'حذف', danger: true)) {
                        d.cancelBook(b.id);
                        d.removeBook(b.id);
                      }
                    },
                  ),
                ]),
              ),
            ),
        ]),
    ];
  }

  List<Widget> _marks(BuildContext context) {
    final all = Store.I.marks;
    if (all.isEmpty) {
      return const [Padding(padding: EdgeInsets.only(top: 60), child: Nothing(CupertinoIcons.bookmark, 'علاماتك في كل الكتب تجتمع هنا.\nوأنت تستمع، اضغط «علامة» لتحفظ الدقيقة مع لون وتعليق.'))];
    }
    final list = _color < 0 ? all : all.where((m) => ((m['color'] as num?)?.toInt() ?? 0) == _color).toList();
    return [
      SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          _ColorPill(label: 'الكل (${all.length})', on: _color < 0, onTap: () => setState(() => _color = -1)),
          for (var i = 0; i < kMarkColors.length; i++)
            if (all.any((m) => ((m['color'] as num?)?.toInt() ?? 0) == i)) _ColorPill(color: kMarkColors[i], label: kMarkNames[i], on: _color == i, onTap: () => setState(() => _color = i)),
        ]),
      ),
      const SizedBox(height: 12),
      for (final m in list) MarkCard(m),
    ];
  }
}

const _listTones = [Color(0xFF007AFF), Color(0xFF34C759), Color(0xFF5856D6), Color(0xFFAF52DE), Color(0xFF30B0C7), Color(0xFFA2845E)];

class _ColorPill extends StatelessWidget {
  final Color? color;
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _ColorPill({this.color, required this.label, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Pulse(
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? (dark ? Colors.white.withValues(alpha: 0.16) : Colors.white) : (dark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.5)),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: on ? toneOf(context) : Colors.transparent, width: 1.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (color != null) ...[Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 7)],
              Text(label, style: TextStyle(fontSize: 13.5, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? toneOf(context) : inkOf(context))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One of his lists: its books, and what can be done with the list itself.
class ListPage extends StatelessWidget {
  final String name;
  const ListPage(this.name, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final ids = Store.I.lists[name];
          if (ids == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
            });
            return const Scaffold();
          }
          final books = [for (final id in ids) if (Library.I.byId[id] != null) Library.I.byId[id]!];
          return Scaffold(
            appBar: AppBar(
              title: Text(name),
              actions: [
                Builder(
                  builder: (bctx) => TopAction(
                    CupertinoIcons.ellipsis,
                    onTap: () async {
                      final box = bctx.findRenderObject() as RenderBox;
                      final v = await showGlassMenu<int>(context, box.localToGlobal(box.size.center(Offset.zero)), [
                        if (name != Store.kLater) const MenuItem(1, 'تغيير الاسم', CupertinoIcons.pencil),
                        MenuItem(2, name == Store.kLater ? 'إفراغ القائمة' : 'حذف القائمة', CupertinoIcons.trash, kRed),
                      ]);
                      if (v == null || !context.mounted) return;
                      if (v == 1) {
                        final to = await askText(context, 'اسم القائمة', initial: name);
                        if (to == null || to.isEmpty || !context.mounted) return;
                        if (Store.I.renameList(name, to)) {
                          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ListPage(to)));
                        } else {
                          toast(context, 'تعذّر تغيير الاسم.', bad: true);
                        }
                      }
                      if (v == 2 && await confirm(context, name == Store.kLater ? 'إفراغ القائمة' : 'حذف القائمة', 'الكتب نفسها تبقى في التطبيق.', yes: name == Store.kLater ? 'إفراغ' : 'حذف', danger: true)) {
                        Store.I.removeList(name);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
            body: books.isEmpty
                ? const Nothing(CupertinoIcons.text_badge_plus, 'القائمة فارغة.\nمن صفحة أي كتاب اضغط «قائمة» لتضيفه إليها.')
                : ListView(
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150),
                    children: [
                      RowsCard(children: [
                        for (final b in books)
                          BookTile(b,
                              trailing: IconButton(
                                tooltip: 'إزالة من القائمة',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(CupertinoIcons.minus_circle, size: 20, color: mutedOf(context)),
                                onPressed: () => Store.I.toggleInList(name, b.id),
                              )),
                      ]),
                    ],
                  ),
          );
        },
      );
}
