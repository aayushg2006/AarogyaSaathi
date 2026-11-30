import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/theme.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../journey/journey_models.dart';
import '../caregiver/caregiver.dart';
import '../journey/journey_screen.dart';
import '../notifications/notifications.dart';
import '../reminders/reminders.dart';

/// "Aaj" — the home screen is the patient's journey, not a chatbot.
/// One clear next step on top, the rest below, the mic always one tap away.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final journey = ref.watch(journeyProvider);
    final name = ref.watch(firstNameProvider).value;
    final steps = journey.value ?? const <JourneyStep>[];
    final open = steps.where((s) => s.isOpen).toList();
    final next = open.isEmpty ? null : open.first;
    final date = DateFormat(
      'EEEE, d MMMM',
      lang == AppLang.en || lang == AppLang.hiLatn ? 'en_IN' : lang.code,
    ).format(DateTime.now());

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          ref.invalidate(careLinksProvider);
          ref.invalidate(remindersProvider);
          ref.invalidate(journeyProvider);
          await ref.read(journeyProvider.future);
        },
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
                  tooltip: tr(lang, 'family.section'),
                  onPressed: () => context.push('/family'),
                  icon: const Icon(
                    Icons.diversity_1_outlined,
                    color: AsColors.inkSoft,
                  ),
                ),
                const NotificationBell(),
                IconButton(
                  tooltip: 'Profile',
                  onPressed: () => context.push('/profile'),
                  icon: const Icon(
                    Icons.person_outline,
                    color: AsColors.inkSoft,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AsSpace.lg),
            Text(
              name == null
                  ? tr(lang, 'greet')
                  : '${tr(lang, 'greet')}, $name ji',
              style: t.headlineMedium,
            ),
            Text(date, style: t.bodySmall),
            const SizedBox(height: AsSpace.md),
            const ToranDivider(),
            const _NextReminder(),
            const _FamilySummary(),
            SectionHeader(tr(lang, 'next.title')),
            if (journey.isLoading && steps.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AsSpace.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (next != null)
              PaperCard(
                accent: AsColors.haldi,
                onTap: () => showStepActions(context, ref, next),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(next.title, style: t.titleLarge)),
                        if (next.isDemo) DemoBadge(tr(lang, 'demo.badge')),
                      ],
                    ),
                    if (next.description != null &&
                        next.description!.isNotEmpty)
                      Text('“${next.description}”', style: t.bodyMedium),
                    const SizedBox(height: AsSpace.xs),
                    Text(
                      '${tr(lang, next.sourceKey)} · ${dueLabel(lang, next.due)}',
                      style: t.bodySmall,
                    ),
                    const SizedBox(height: AsSpace.md),
                    Row(
                      children: [
                        if (next.kind == 'test')
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => context.go(
                                Uri(
                                  path: '/find',
                                  queryParameters: {
                                    'kind': 'lab',
                                    'test': next.title,
                                  },
                                ).toString(),
                              ),
                              icon: const Icon(Icons.place_outlined),
                              label: Text(tr(lang, 'tab.find')),
                            ),
                          ),
                        if (next.kind == 'test')
                          const SizedBox(width: AsSpace.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: next.isDemo
                                ? null
                                : () => showStepActions(context, ref, next),
                            icon: const Icon(Icons.check_circle_outline),
                            label: Text(tr(lang, 'journey.markDone')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              PaperCard(
                child: Text(
                  tr(lang, steps.isEmpty ? 'journey.empty' : 'journey.allDone'),
                  style: t.bodyLarge,
                ),
              ),
            if (open.length > 1) ...[
              SectionHeader(tr(lang, 'pending.title')),
              for (final s in open.skip(1)) ...[
                PaperCard(
                  onTap: () => showStepActions(context, ref, s),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.title, style: t.titleSmall),
                            Text(
                              '${tr(lang, s.sourceKey)} · ${dueLabel(lang, s.due)}',
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      StatusChip(
                        status: s.status,
                        label: tr(lang, s.statusKey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AsSpace.sm),
              ],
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
      ),
    );
  }
}

/// The next reminder, one line, opens the Reminders tab.
class _NextReminder extends ConsumerWidget {
  const _NextReminder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final list =
        (ref.watch(remindersProvider).value ?? const <Reminder>[])
            .where((r) => r.upcoming)
            .toList()
          ..sort((a, b) => a.at.compareTo(b.at));
    if (list.isEmpty) return const SizedBox.shrink();
    final r = list.first;
    return Padding(
      padding: const EdgeInsets.only(top: AsSpace.md),
      child: PaperCard(
        onTap: () => context.go('/reminders'),
        child: Row(
          children: [
            const Icon(Icons.alarm, color: AsColors.mor),
            const SizedBox(width: AsSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(lang, 'reminders.next'), style: t.labelMedium),
                  Text(r.title, style: t.titleSmall),
                  Text(reminderLabel(lang, r.at), style: t.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AsColors.inkFaint),
          ],
        ),
      ),
    );
  }
}

/// Shown only for caregivers: who they help, with pending / overdue counts.
class _FamilySummary extends ConsumerWidget {
  const _FamilySummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final helped = ref.watch(careLinksProvider).value?.iHelp ?? const [];
    if (helped.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AsSpace.md),
      child: PaperCard(
        accent: AsColors.mor,
        onTap: () => context.push('/family'),
        child: Row(
          children: [
            const Icon(Icons.diversity_1_outlined, color: AsColors.mor),
            const SizedBox(width: AsSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(lang, 'family.section'), style: t.labelMedium),
                  for (final l in helped)
                    Builder(
                      builder: (context) {
                        final steps = l.permissions['journey'] == true
                            ? ref
                                  .watch(familyJourneyProvider(l.patientId))
                                  .value
                            : null;
                        final open = steps?.where((s) => s.isOpen).length;
                        return Text(
                          '${l.patientName ?? tr(lang, 'family.someone')}'
                          '${open == null ? '' : ' · $open ${tr(lang, 'family.pendingCount')}'}',
                          style: t.titleSmall,
                        );
                      },
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AsColors.inkFaint),
          ],
        ),
      ),
    );
  }
}
