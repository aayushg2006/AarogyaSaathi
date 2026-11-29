import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/theme.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../journey/journey_models.dart';

/// "Aaj" — the home screen is the patient's journey, not a chatbot.
/// One clear next step on top, the rest below, the mic always one tap away.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final steps = ref.watch(journeyStepsProvider);
    final pending = steps.where((s) => s.status != StepStatus.done).toList();
    final next = pending.isEmpty ? null : pending.first;
    final t = Theme.of(context).textTheme;
    final date = DateFormat(
      'EEEE, d MMMM',
      lang == AppLang.en || lang == AppLang.hiLatn ? 'en_IN' : lang.code,
    ).format(DateTime.now());

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AsSpace.page,
          AsSpace.lg,
          AsSpace.page,
          120,
        ),
        children: [
          Row(
            children: [
              Text('आरोग्य साथी', style: wordmarkStyle(size: 22)),
              const Spacer(),
              IconButton(
                tooltip: 'Profile',
                onPressed: () => context.push('/profile'),
                icon: const Icon(Icons.person_outline, color: AsColors.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: AsSpace.lg),
          Text('${tr(lang, 'greet')}, Sunita ji', style: t.headlineMedium),
          Text(date, style: t.bodySmall),
          const SizedBox(height: AsSpace.md),
          const ToranDivider(),
          SectionHeader(tr(lang, 'next.title')),
          if (next != null)
            PaperCard(
              accent: AsColors.haldi,
              onTap: () => context.go('/journey'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(next.title, style: t.titleLarge)),
                      if (next.isDemo) DemoBadge(tr(lang, 'demo.badge')),
                    ],
                  ),
                  const SizedBox(height: AsSpace.xs),
                  Text(
                    '${tr(lang, next.sourceKey)} · ${_dueLabel(next.due)}',
                    style: t.bodySmall,
                  ),
                  const SizedBox(height: AsSpace.md),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.go('/find'),
                          icon: const Icon(Icons.place_outlined),
                          label: Text(tr(lang, 'tab.find')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          SectionHeader(tr(lang, 'pending.title')),
          for (final s in steps) ...[
            PaperCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.title, style: t.titleSmall),
                        Text(_dueLabel(s.due), style: t.bodySmall),
                      ],
                    ),
                  ),
                  StatusChip(
                    status: s.status,
                    label: tr(
                      lang,
                      s.status == StepStatus.done
                          ? 'status.done'
                          : 'status.pending',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AsSpace.sm),
          ],
          const SizedBox(height: AsSpace.lg),
          Center(
            child: Text(
              tr(lang, 'mic.ask.example'),
              style: t.bodyMedium?.copyWith(color: AsColors.inkSoft),
            ),
          ),
        ],
      ),
    );
  }

  static String _dueLabel(DateTime? d) =>
      d == null ? '' : DateFormat('d MMM, EEE', 'en_IN').format(d);
}
