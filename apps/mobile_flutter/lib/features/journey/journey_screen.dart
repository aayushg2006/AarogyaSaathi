import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import 'journey_models.dart';

/// "Safar" — vertical timeline of confirmed steps, each showing where it came from.
class JourneyScreen extends ConsumerWidget {
  const JourneyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final steps = ref.watch(journeyStepsProvider);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'tab.journey'))),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AsSpace.page,
          AsSpace.sm,
          AsSpace.page,
          120,
        ),
        itemCount: steps.length,
        itemBuilder: (context, i) {
          final s = steps[i];
          final done = s.status == StepStatus.done;
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.only(top: 20),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done ? AsColors.neem : AsColors.card,
                          border: Border.all(
                            color: done ? AsColors.neem : AsColors.neel,
                            width: 2,
                          ),
                        ),
                      ),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(width: 2, color: AsColors.line),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AsSpace.sm),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AsSpace.md),
                    child: PaperCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(s.title, style: t.titleMedium),
                              ),
                              StatusChip(
                                status: s.status,
                                label: tr(
                                  lang,
                                  done ? 'status.done' : 'status.pending',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AsSpace.xs),
                          Row(
                            children: [
                              Text(
                                '${tr(lang, s.sourceKey)}'
                                '${s.due == null ? '' : ' · ${DateFormat('d MMM', 'en_IN').format(s.due!)}'}',
                                style: t.bodySmall,
                              ),
                              const Spacer(),
                              if (s.isDemo) DemoBadge(tr(lang, 'demo.badge')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
