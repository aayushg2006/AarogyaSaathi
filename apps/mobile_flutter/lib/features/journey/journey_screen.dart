import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/api_client.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import 'journey_models.dart';

String dueLabel(AppLang lang, DateTime? d) => d == null
    ? tr(lang, 'journey.noDate')
    : DateFormat('d MMM, EEE', 'en_IN').format(d);

/// Tap a step: done / postpone / not applicable, each through the confirm sheet.
Future<void> showStepActions(
  BuildContext context,
  WidgetRef ref,
  JourneyStep step,
) async {
  final lang = ref.read(langProvider);
  if (step.isDemo || step.id == null) return;
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: AsColors.card,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              step.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(dueLabel(lang, step.due)),
          ),
          for (final (key, icon, color)
              in step.isOpen
                  ? [
                      ('completed', Icons.check_circle_outline, AsColors.neem),
                      ('postponed', Icons.event_outlined, AsColors.neel),
                      (
                        'not_applicable',
                        Icons.remove_circle_outline,
                        AsColors.inkSoft,
                      ),
                    ]
                  : [('planned', Icons.undo, AsColors.neel)])
            ListTile(
              minTileHeight: AsSize.minTap,
              leading: Icon(icon, color: color),
              title: Text(
                tr(lang, switch (key) {
                  'completed' => 'journey.markDone',
                  'postponed' => 'journey.postpone',
                  'not_applicable' => 'journey.notApplicable',
                  _ => 'journey.reopen',
                }),
              ),
              onTap: () => Navigator.pop(context, key),
            ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;

  DateTime? newDate;
  if (choice == 'postponed') {
    final now = DateTime.now();
    newDate = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (newDate == null || !context.mounted) return;
  }
  final ok = await showConfirmSheet(
    context,
    title: tr(lang, 'confirm.title'),
    rows: [
      (
        step.title,
        tr(lang, switch (choice) {
          'completed' => 'status.done',
          'postponed' => 'status.postponed',
          'not_applicable' => 'status.notApplicable',
          _ => 'status.pending',
        }),
      ),
      if (newDate != null)
        (
          tr(lang, 'journey.newDate'),
          DateFormat('d MMM y, EEE', 'en_IN').format(newDate),
        ),
    ],
    source: tr(lang, 'source.you'),
    yesLabel: tr(lang, 'confirm.yes'),
    noLabel: tr(lang, 'confirm.no'),
  );
  if (!ok || !context.mounted) return;
  try {
    await ref
        .read(journeyApiProvider)
        .updateStep(step.id!, choice, dueDate: newDate);
    ref.invalidate(journeyProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'journey.updated'))));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'voice.err.network'))));
    }
    apiErrorCode(
      e,
    ); // keep the code path for debugging; nothing sensitive is shown
  }
}

/// "Safar" — vertical timeline of confirmed steps, each showing where it came from.
class JourneyScreen extends ConsumerWidget {
  const JourneyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final journey = ref.watch(journeyProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'tab.journey'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(journeyProvider.future),
        child: switch (journey) {
          AsyncData(:final value) when value.isEmpty => ListView(
            padding: const EdgeInsets.all(AsSpace.page),
            children: [
              const SizedBox(height: AsSpace.xxl),
              const Icon(
                Icons.route_outlined,
                size: 56,
                color: AsColors.inkFaint,
              ),
              const SizedBox(height: AsSpace.lg),
              Text(
                tr(lang, 'journey.empty'),
                style: t.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
          AsyncData(:final value) => ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AsSpace.page,
              AsSpace.sm,
              AsSpace.page,
              120,
            ),
            itemCount: value.length,
            itemBuilder: (context, i) => _TimelineRow(
              step: value[i],
              isLast: i == value.length - 1,
              lang: lang,
            ),
          ),
          AsyncError() => ListView(
            padding: const EdgeInsets.all(AsSpace.page),
            children: [
              Text(
                tr(lang, 'voice.err.network'),
                style: t.bodyMedium?.copyWith(color: AsColors.mitti),
              ),
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _TimelineRow extends ConsumerWidget {
  const _TimelineRow({
    required this.step,
    required this.isLast,
    required this.lang,
  });

  final JourneyStep step;
  final bool isLast;
  final AppLang lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final done = step.status == StepStatus.done;
    final dotColor = switch (step.status) {
      StepStatus.done => AsColors.neem,
      StepStatus.skipped => AsColors.inkFaint,
      _ => AsColors.neel,
    };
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
                    color: done ? dotColor : AsColors.card,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: AsColors.line)),
              ],
            ),
          ),
          const SizedBox(width: AsSpace.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AsSpace.md),
              child: PaperCard(
                onTap: () => showStepActions(context, ref, step),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(step.title, style: t.titleMedium)),
                        StatusChip(
                          status: step.status,
                          label: tr(lang, step.statusKey),
                        ),
                      ],
                    ),
                    if (step.description != null &&
                        step.description!.isNotEmpty) ...[
                      const SizedBox(height: AsSpace.xs),
                      Text('“${step.description}”', style: t.bodyMedium),
                    ],
                    const SizedBox(height: AsSpace.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${tr(lang, step.sourceKey)} · ${dueLabel(lang, step.due)}',
                            style: t.bodySmall,
                          ),
                        ),
                        if (step.isDemo) DemoBadge(tr(lang, 'demo.badge')),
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
  }
}
