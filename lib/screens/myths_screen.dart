// صفحة «خدعولك فقالوا» (كانت قسم في الرئيسية)
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class MythsScreen extends StatelessWidget {
  const MythsScreen({super.key});

  @override
  Widget build(BuildContext context) => const SiteScaffold(
        page: 'myths',
        children: [
          PageHero(
            kicker: 'الباب الثالث',
            title: '*خدعولك* فقالوا',
            body: 'في كل عدد خمس جمل بنسمعها كتير. اختار العدد، دوس على الكارت واقلبه تعرف الحقيقة.',
            fan: ['assets/images/c3.jpg', 'assets/images/c4.jpg', 'assets/images/c5.jpg'],
          ),
          _Myths(),
        ],
      );
}

class _Myths extends StatefulWidget {
  const _Myths();
  @override
  State<_Myths> createState() => _MythsState();
}

class _MythsState extends State<_Myths> {
  int _issue = 1; // العدد المعروض (الأول أول ما تفتح الصفحة)

  @override
  Widget build(BuildContext context) {
    final myths = kMythsByIssue[_issue];
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _IssuePicker(selected: _issue, onPick: (n) => setState(() => _issue = n)),
        const SizedBox(height: 32),
        // الـ key بيخلّي الكروت تتبني من جديد (وتتكرّر حركة الظهور) لما تبدّل العدد
        KeyedSubtree(
          key: ValueKey(_issue),
          child: myths == null
              ? _Soon(issue: kIssues.firstWhere((i) => i.n == _issue))
              : AutoGrid(minWidth: 250, gap: 22, fit: true, children: [
                  for (var i = 0; i < myths.length; i++) Reveal(delayMs: (i % 3) * 80, child: _FlipCard(myths[i])),
                ]),
        ),
      ]),
    );
  }
}

/// أزرار اختيار العدد
class _IssuePicker extends StatelessWidget {
  const _IssuePicker({required this.selected, required this.onPick});
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final i in kIssues)
        Tap(
          onTap: () => onPick(i.n),
          label: 'العدد ${arNum(i.n)}',
          selected: i.n == selected,
          builder: (c, s) {
            final on = i.n == selected;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: on ? pal.accent : (s.hover ? alpha(pal.fg, .08) : const Color(0x00000000)),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: on ? pal.accent : pal.line, width: 2.5),
              ),
              child: Text('العدد ${arNum(i.n)}', style: bodyStyle(on ? pal.onAccent : pal.fg, 16, w: FontWeight.w700, height: 1.5)),
            );
          },
        ),
    ]);
  }
}

/// العدد اللي لسه مفاهيمه ماطلعتش
class _Soon extends StatelessWidget {
  const _Soon({required this.issue});
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final named = issue.title != 'قريبًا';
    final where = named ? 'العدد ${arNum(issue.n)}: ${issue.title}' : 'العدد ${arNum(issue.n)}';
    return Reveal(
      delayMs: 0,
      child: DashedBox(
        color: pal.line,
        fill: alpha(pal.card, .5),
        radius: 24,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 260),
          padding: const EdgeInsets.all(32),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('انتظرونا', textAlign: TextAlign.center, style: headStyle(pal.fg, 44, height: 1.5)),
            const SizedBox(height: 8),
            Text('خمس جمل جديدة بنفكّكها في $where.', textAlign: TextAlign.center, style: bodyStyle(pal.muted, 17.6)),
          ]),
        ),
      ),
    );
  }
}

class _FlipCard extends StatefulWidget {
  const _FlipCard(this.m);
  final Myth m;
  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> {
  bool _flipped = false;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget face(Color bg, Widget child) => Container(
          constraints: const BoxConstraints(minHeight: 290),
          padding: const EdgeInsets.all(26),
          alignment: Alignment.centerRight,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(24), border: Border.all(color: pal.line, width: 3)),
          child: child,
        );
    final front = face(
      pal.accent,
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('«${widget.m.claim}»', style: headStyle(pal.onAccent, 27.2, height: 1.6)),
        const SizedBox(height: 14),
        Text('دوس واقلب ↻', style: bodyStyle(pal.onAccent, 15.2, w: FontWeight.w700, height: 1.6)),
      ]),
    );
    final back = face(
      pal.y,
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('الحقيقة', style: headStyle(kDeepGreen, 27.2, height: 1.45)),
        Text(widget.m.truth, style: bodyStyle(kDeepGreen, 17.3, w: FontWeight.w500, height: 1.85)),
      ]),
    );
    return Tap(
      onTap: () => setState(() => _flipped = !_flipped),
      label: widget.m.claim,
      selected: _flipped,
      radius: 24,
      builder: (c, s) => Stack(children: [
        // بنحجز مكان أطول وجه عشان الكارت ما يتغيّرش حجمه وقت القلب
        Opacity(opacity: 0, child: ExcludeSemantics(child: IgnorePointer(child: front))),
        Opacity(opacity: 0, child: ExcludeSemantics(child: IgnorePointer(child: back))),
        Positioned.fill(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _flipped ? 1.0 : 0.0),
            duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 700),
            curve: Curves.ease,
            builder: (c, t, _) {
              final angle = t * pi;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .001)
                  ..rotateY(angle),
                child: t < .5 ? front : Transform(alignment: Alignment.center, transform: Matrix4.rotationY(pi), child: back),
              );
            },
          ),
        ),
      ]),
    );
  }
}

