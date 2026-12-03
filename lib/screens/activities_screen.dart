// الأنشطة (activities.html) + فورم «أضف نشاط جديد»
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({super.key});
  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  int _cur = 0; // ٠ = الكل
  bool _open = false;
  int _issue = 1;
  String _code = '';
  final _t = TextEditingController(), _tm = TextEditingController(), _m = TextEditingController(), _s = TextEditingController();

  @override
  void dispose() {
    for (final c in [_t, _tm, _m, _s]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if ([_t, _tm, _m, _s].any((c) => c.text.trim().isEmpty)) {
      showToast(context, 'املا كل الحقول الأول.');
      return;
    }
    final app = context.app;
    final a = Activity(
      issue: _issue,
      title: _t.text.trim(),
      time: _tm.text.trim(),
      materials: _m.text.trim(),
      steps: _s.text.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
    );
    try {
      await app.addActivity(a);
      if (!mounted) return;
      if (app.backend.remote) {
        showToast(context, 'اتنشر النشاط، والمشتركين هيوصلهم إشعار وإيميل.');
      } else {
        setState(() => _code = a.toDartCode());
      }
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش ننشر النشاط. تأكد إنك مشرف وجرّب تاني.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final all = context.app.activities;
    final list = all.where((a) => _cur == 0 || a.issue == _cur).toList();
    final chips = <MapEntry<int, String>>[const MapEntry(0, 'الكل'), for (final i in kIssues) MapEntry(i.n, 'العدد ${arNum(i.n)}')];

    return SiteScaffold(
      page: 'activities',
      children: [
        const PageHero(
          kicker: 'جرّب بنفسك',
          title: 'أنشطة *منظور*',
          body: 'في كل عدد نشاط صغير تجرّبه بنفسك. اختار العدد وابدأ.',
          fan: ['assets/images/c3.jpg', 'assets/images/c5.jpg', 'assets/images/c6.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 48, 0, 84),
          child: W(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                container: true,
                label: 'فلترة حسب العدد',
                child: Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final c in chips)
                    Tap(
                      onTap: () => setState(() => _cur = c.key),
                      label: c.value,
                      selected: _cur == c.key,
                      builder: (ctx, s) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                        decoration: BoxDecoration(color: _cur == c.key ? pal.accent : pal.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: _cur == c.key ? pal.accent : pal.line, width: 3)),
                        child: Text(c.value, style: bodyStyle(_cur == c.key ? pal.onAccent : pal.fg, 16, w: FontWeight.w700, height: 1.7)),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 22),
              if (list.isEmpty)
                Text('مفيش أنشطة للعدد ده لسه.', style: bodyStyle(pal.fg, 17.6))
              else
                AutoGrid(minWidth: 270, children: [for (var i = 0; i < list.length; i++) Reveal(delayMs: (i % 3) * 80, child: _ActivityCard(list[i]))]),
              const SizedBox(height: 44),
              if (context.app.canPublish) _addForm(pal),
            ]),
          ),
        ),
      ],
    );
  }

  // ===== فورم إضافة نشاط =====
  Widget _addForm(Pal pal) {
    InputDecoration deco() => InputDecoration(
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFFFFAF0),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
        );
    final inStyle = bodyStyle(const Color(0xFF12281F), 16, w: FontWeight.w500, height: 1.5);
    Widget lbl(String t, Widget f) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: bodyStyle(kDeepGreen, 16, w: FontWeight.w700, height: 1.6)),
            const SizedBox(height: 4),
            f,
          ]),
        );
    Widget pill(String t, VoidCallback f) => Tap(
          onTap: f,
          label: t,
          builder: (c, s) => AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
            decoration: BoxDecoration(color: s.hover ? pal.g2 : kDeepGreen, borderRadius: BorderRadius.circular(99)),
            child: Text(t, style: bodyStyle(pal.y, 16, w: FontWeight.w700, height: 1.5)),
          ),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tap(
          onTap: () => setState(() => _open = !_open),
          label: 'أضف نشاط جديد',
          selected: _open,
          radius: 12,
          builder: (c, s) => Text('＋ أضف نشاط جديد', style: headStyle(kDeepGreen, 24, height: 1.6)),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: kEase,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      lbl(
                        'العدد',
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _issue,
                              isExpanded: true,
                              dropdownColor: const Color(0xFFFFFAF0),
                              style: inStyle,
                              items: [for (final i in kIssues) DropdownMenuItem(value: i.n, child: Text('العدد ${arNum(i.n)}', style: inStyle))],
                              onChanged: (v) => setState(() => _issue = v ?? 1),
                            ),
                          ),
                        ),
                      ),
                      lbl('اسم النشاط', TextField(controller: _t, style: inStyle, decoration: deco())),
                      lbl('المدة', TextField(controller: _tm, style: inStyle, decoration: deco().copyWith(hintText: '١٠ دقايق'))),
                      lbl('الأدوات', TextField(controller: _m, style: inStyle, decoration: deco().copyWith(hintText: 'ورقة وقلم'))),
                      lbl('الخطوات (خطوة في كل سطر)', TextField(controller: _s, style: inStyle, minLines: 5, maxLines: 8, decoration: deco())),
                      Align(alignment: AlignmentDirectional.centerStart, child: pill(context.app.backend.remote ? 'انشر النشاط' : 'جهّز الكود', _submit)),
                      if (_code.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text('اتضاف النشاط وهو ظاهر فوق. ولو عايزه يفضل في الكود نفسه، انسخ ده والصقه جوه kActivities في lib/data/content.dart:', style: bodyStyle(kDeepGreen, 15.2, w: FontWeight.w700, height: 1.7)),
                        const SizedBox(height: 8),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
                            child: SelectableText(_code, style: const TextStyle(fontFamily: 'monospace', fontSize: 14, color: Color(0xFF12281F), height: 1.5)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: pill('انسخ الكود', () async {
                            await Clipboard.setData(ClipboardData(text: _code));
                            if (mounted) showToast(context, 'اتنسخ الكود.');
                          }),
                        ),
                      ],
                    ]),
                  ),
                ),
        ),
      ]),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard(this.a);
  final Activity a;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final cover = kIssues.where((i) => i.n == a.issue && i.cover != null).map((i) => i.cover!).firstOrNull;
    Widget meta(IconData ic, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, size: 17, color: pal.muted),
          const SizedBox(width: 4),
          Text(t, style: bodyStyle(pal.muted, 17.6, height: 1.6)),
        ]);
    return NBox(
      radius: 22,
      padding: const EdgeInsets.all(22),
      shadowColor: pal.y,
      lift: 4,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (cover != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 16 / 9, child: Image.asset(cover, fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true))),
          ),
        Kicker('العدد ${arNum(a.issue)}'),
        Text(a.title, style: headStyle(pal.fg, 26.4, height: 1.45)),
        const SizedBox(height: 6),
        Wrap(spacing: 10, children: [meta(Icons.timer_outlined, a.time), meta(Icons.work_outline, a.materials)]),
        const SizedBox(height: 8),
        for (var i = 0; i < a.steps.length; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 26, child: Text('${arNum(i + 1)}.', style: bodyStyle(pal.fg, 17.6))),
              Expanded(child: Text(a.steps[i], style: bodyStyle(pal.fg, 17.6))),
            ]),
          ),
      ]),
    );
  }
}
