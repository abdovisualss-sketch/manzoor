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
            body: 'خمس جمل بنسمعها كتير. دوس على الكارت واقلبه تعرف الحقيقة.',
            fan: ['assets/images/c3.jpg', 'assets/images/c4.jpg', 'assets/images/c5.jpg'],
          ),
          _Myths(),
        ],
      );
}

class _Myths extends StatelessWidget {
  const _Myths();
  @override
  Widget build(BuildContext context) => Section(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AutoGrid(minWidth: 250, gap: 22, fit: true, children: [
            for (var i = 0; i < kMyths.length; i++) Reveal(delayMs: (i % 3) * 80, child: _FlipCard(kMyths[i])),
          ]),
        ]),
      );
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

