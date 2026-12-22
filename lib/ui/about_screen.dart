import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../knowledge/faq.dart';
import 'sensors_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// "How does it work and how safe is it?" Plain words, the same text as the website.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Safety and how it works')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.verified_user_outlined, color: p.good),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Your data stays on your phone',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
              ),
            ]),
            const SizedBox(height: 10),
            for (final s in safetyPoints)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.title, style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
                  Text(s.text, style: TextStyle(color: p.muted, height: 1.35)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.sensors),
            title: const Text('Which sensor does what'),
            subtitle: const Text('See each sensor\'s job and switch it off'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SensorsScreen(c: c))),
          ),
        ),
        const SizedBox(height: 8),
        SectionTitle('Questions and answers'),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < faqItems.length; i++) ...[
              if (i > 0) Divider(height: 1, color: p.line),
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: Text(faqItems[i].q, style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(faqItems[i].a, style: TextStyle(color: p.muted, height: 1.4))],
                ),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}
