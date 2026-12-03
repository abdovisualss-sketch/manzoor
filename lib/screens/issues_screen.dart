// أرشيف الأعداد (issues.html)
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../services/pdf.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class IssuesScreen extends StatelessWidget {
  const IssuesScreen({super.key});

  @override
  Widget build(BuildContext context) => SiteScaffold(
        page: 'issues',
        children: [
          const PageHero(
            kicker: 'الأرشيف',
            title: 'كل *أعداد* منظور',
            body: 'العدد الأول طالع، والباقي جاي في الطريق. اقرأ أي عدد جوه الموقع أو نزّله PDF.',
            fan: ['assets/images/c1.jpg', 'assets/images/cover.jpg', 'assets/images/c4.jpg'],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 48, 0, 84),
            child: W(
              child: AutoGrid(minWidth: 270, children: [
                for (var i = 0; i < kIssues.length; i++) Reveal(delayMs: (i % 3) * 80, child: _IssueCard(kIssues[i])),
              ]),
            ),
          ),
        ],
      );
}

class _IssueCard extends StatelessWidget {
  const _IssueCard(this.issue);
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final head = [
      Kicker('العدد ${arNum(issue.n)}', center: true),
      Text(issue.title, textAlign: TextAlign.center, style: headStyle(pal.fg, 26.4, height: 1.45)),
      Text(issue.date, textAlign: TextAlign.center, style: bodyStyle(pal.muted, 17.6)),
    ];
    if (!issue.out) {
      return DashedBox(
        color: pal.line,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 230),
              child: AspectRatio(
                aspectRatio: 620 / 877,
                child: DashedBox(color: pal.line, radius: 14, fill: pal.bgAlt, child: Center(child: StarShape(size: 48, color: pal.muted, points: 4, inner: .32))),
              ),
            ),
            const SizedBox(height: 12),
            ...head,
          ]),
        ),
      );
    }
    return NBox(
      radius: 22,
      padding: const EdgeInsets.all(22),
      shadowColor: pal.y,
      lift: 6,
      child: Column(children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 230),
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: pal.line, width: 3)),
            child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset(issue.cover!, width: double.infinity, fit: BoxFit.fitWidth, semanticLabel: 'غلاف العدد ${arNum(issue.n)}')),
          ),
        ),
        const SizedBox(height: 12),
        ...head,
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, children: [
          NBtn(label: 'تصفّح', icon: Icons.menu_book_outlined, kind: BtnKind.yellow, small: true, onTap: () => goTo(context, '/read', args: ReaderArgs(issue: issue.n))),
          NBtn(label: 'PDF', icon: Icons.file_download_outlined, small: true, onTap: () => downloadIssue(context, issue)),
        ]),
      ]),
    );
  }
}
