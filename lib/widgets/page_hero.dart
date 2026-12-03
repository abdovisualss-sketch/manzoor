// رأس الصفحات الداخلية (.pagehero): عنوان + وصف + مروحة أغلفة
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'fx.dart';

class PageHero extends StatelessWidget {
  const PageHero({super.key, required this.kicker, required this.title, required this.body, required this.fan});
  final String kicker, title, body;
  final List<String> fan;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Rise(index: 0, child: Kicker(kicker)),
      Rise(index: 1, child: Heading(title, color: pal.cr)),
      Rise(index: 2, child: Prose(body, color: pal.cr)),
    ]);
    final wide = context.vw > 760;
    return Container(
      width: double.infinity,
      color: pal.g,
      padding: const EdgeInsets.symmetric(vertical: 52),
      child: W(
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Expanded(child: text), const SizedBox(width: 30), Padding(padding: const EdgeInsetsDirectional.only(end: 20), child: Fan(images: fan))])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [text, const SizedBox(height: 10), Center(child: Fan(images: fan))]),
      ),
    );
  }
}

/// حدود متقطّعة (للأعداد القادمة)
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, required this.color, this.radius = 22, this.fill});
  final Widget child;
  final Color color;
  final double radius;
  final Color? fill;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _DashPainter(color, radius, fill), child: child);
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.radius, this.fill);
  final Color color;
  final double radius;
  final Color? fill;
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Rect.fromLTWH(1.5, 1.5, size.width - 3, size.height - 3), Radius.circular(radius));
    if (fill != null) canvas.drawRRect(rr, Paint()..color = fill!);
    final path = Path()..addRRect(rr);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, (d + 8).clamp(0, m.length).toDouble()), paint);
        d += 13;
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => o.color != color || o.radius != radius || o.fill != fill;
}
