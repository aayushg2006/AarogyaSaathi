import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/api_client.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../journey/journey_models.dart';
import '../journey/journey_screen.dart' show dueLabel;
import '../prescriptions/rx_api.dart';
import '../reminders/reminders.dart';
import '../reminders/reminders_screen.dart' show ReminderTile;
import 'caregiver.dart';

final familyRemindersProvider = FutureProvider.autoDispose
    .family<List<Reminder>, String>((ref, patientId) async {
      final r = await ref
          .watch(apiClientProvider)
          .get<Map<String, dynamic>>(
            '/api/v1/reminders',
            queryParameters: {'patient_id': patientId},
          );
      return [
        for (final x in (r.data!['reminders'] as List))
          Reminder.fromJson(Map<String, dynamic>.from(x as Map)),
      ];
    });

final familyDocsProvider = FutureProvider.autoDispose
    .family<List<Prescription>, String>((ref, patientId) async {
      final r = await ref
          .watch(apiClientProvider)
          .get<Map<String, dynamic>>(
            '/api/v1/prescriptions',
            queryParameters: {'patient_id': patientId},
          );
      return [
        for (final x in (r.data!['prescriptions'] as List))
          Prescription.fromJson(Map<String, dynamic>.from(x as Map)),
      ];
    });

/// "Family care": everyone I help (open one for their journey, reminders and
/// documents, read-only), then who helps me and how to join with a code.
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final async = ref.watch(careLinksProvider);
    final links = async.value ?? const CareLinks([], []);
    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'family.section'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(careLinksProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AsSpace.page,
            AsSpace.sm,
            AsSpace.page,
            AsSpace.xl,
          ),
          children: [
            SectionHeader(tr(lang, 'family.helpingTitle')),
            if (async.isLoading && links.iHelp.isEmpty)
              const Center(child: CircularProgressIndicator())
            else if (links.iHelp.isEmpty)
              PaperCard(
                child: Text(tr(lang, 'family.noneHelping'), style: t.bodyLarge),
              ),
            for (final l in links.iHelp) ...[
              _PatientCard(link: l, lang: lang),
              const SizedBox(height: AsSpace.sm),
            ],
            const SizedBox(height: AsSpace.md),
            const FamilySection(),
          ],
        ),
      ),
    );
  }
}

class _PatientCard extends ConsumerWidget {
  const _PatientCard({required this.link, required this.lang});

  final CareLink link;
  final AppLang lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final canJourney = link.permissions['journey'] == true;
    final steps = canJourney
        ? ref.watch(familyJourneyProvider(link.patientId)).value
        : null;
    final open = steps?.where((s) => s.isOpen).toList() ?? const [];
    final now = DateTime.now();
    final overdue = open.where((s) => s.due != null && s.due!.isBefore(now));
    return PaperCard(
      accent: overdue.isNotEmpty ? AsColors.mitti : AsColors.mor,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PatientCareScreen(link: link)),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: AsColors.morTint,
            child: Icon(Icons.favorite_outline, color: AsColors.mor),
          ),
          const SizedBox(width: AsSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  link.patientName ?? tr(lang, 'family.someone'),
                  style: t.titleMedium,
                ),
                if (steps != null)
                  Text(
                    '${open.length} ${tr(lang, 'family.pendingCount')}'
                    '${overdue.isEmpty ? '' : ' · ${overdue.length} ${tr(lang, 'family.overdue')}'}',
                    style: t.bodySmall?.copyWith(
                      color: overdue.isEmpty ? null : AsColors.mitti,
                    ),
                  ),
                Text(
                  [
                    for (final k in ['journey', 'reminders', 'documents'])
                      if (link.permissions[k] == true)
                        tr(lang, 'family.perm.$k'),
                  ].join(' · '),
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AsColors.inkFaint),
        ],
      ),
    );
  }
}

/// One person I help: everything they shared, read-only.
class PatientCareScreen extends ConsumerWidget {
  const PatientCareScreen({super.key, required this.link});

  final CareLink link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final p = link.permissions;
    final name = link.patientName ?? tr(lang, 'family.someone');

    Widget notShared() => PaperCard(
      child: Row(
        children: [
          const Icon(Icons.lock_outline, color: AsColors.inkFaint),
          const SizedBox(width: AsSpace.sm),
          Text(tr(lang, 'family.notShared'), style: t.bodyMedium),
        ],
      ),
    );

    Widget loading<T>(AsyncValue<T> a, Widget Function(T) build) => a.when(
      data: build,
      loading: () => const Padding(
        padding: EdgeInsets.all(AsSpace.md),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => PaperCard(child: Text(tr(lang, 'voice.err.network'))),
    );

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(familyJourneyProvider(link.patientId));
          ref.invalidate(familyRemindersProvider(link.patientId));
          ref.invalidate(familyDocsProvider(link.patientId));
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AsSpace.page,
            AsSpace.sm,
            AsSpace.page,
            AsSpace.xl,
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(AsSpace.md),
              decoration: BoxDecoration(
                color: AsColors.morTint,
                borderRadius: BorderRadius.circular(AsRadius.md),
              ),
              child: Row(
                children: [
                  const Icon(Icons.visibility_outlined, color: AsColors.mor),
                  const SizedBox(width: AsSpace.sm),
                  Expanded(
                    child: Text(
                      tr(lang, 'family.readOnly'),
                      style: t.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            SectionHeader(tr(lang, 'family.perm.journey')),
            if (p['journey'] != true)
              notShared()
            else
              loading(ref.watch(familyJourneyProvider(link.patientId)), (
                steps,
              ) {
                if (steps.isEmpty) {
                  return PaperCard(child: Text(tr(lang, 'family.noSteps')));
                }
                return Column(
                  children: [
                    for (final s in steps) ...[
                      _StepRow(step: s, lang: lang),
                      const SizedBox(height: AsSpace.sm),
                    ],
                  ],
                );
              }),
            SectionHeader(tr(lang, 'family.perm.reminders')),
            if (p['reminders'] != true)
              notShared()
            else
              loading(ref.watch(familyRemindersProvider(link.patientId)), (
                list,
              ) {
                if (list.isEmpty) {
                  return PaperCard(child: Text(tr(lang, 'reminder.none')));
                }
                return Column(
                  children: [
                    for (final r in list) ...[
                      ReminderTile(reminder: r, lang: lang),
                      const SizedBox(height: AsSpace.sm),
                    ],
                  ],
                );
              }),
            SectionHeader(tr(lang, 'family.docs')),
            if (p['documents'] != true)
              notShared()
            else
              loading(ref.watch(familyDocsProvider(link.patientId)), (docs) {
                if (docs.isEmpty) {
                  return PaperCard(child: Text(tr(lang, 'family.noDocs')));
                }
                return Column(
                  children: [
                    for (final d in docs) ...[
                      PaperCard(
                        child: Row(
                          children: [
                            Icon(
                              d.docType == 'report'
                                  ? Icons.biotech_outlined
                                  : Icons.description_outlined,
                              color: AsColors.neel,
                            ),
                            const SizedBox(width: AsSpace.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tr(
                                      lang,
                                      d.docType == 'report'
                                          ? 'family.report'
                                          : 'family.prescription',
                                    ),
                                    style: t.titleSmall,
                                  ),
                                  Text(
                                    DateFormat(
                                      'd MMM y',
                                      'en_IN',
                                    ).format(d.docDate ?? d.createdAt),
                                    style: t.bodySmall,
                                  ),
                                  if (d.explanation != null)
                                    Text(
                                      d.explanation!,
                                      style: t.bodySmall,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AsSpace.sm),
                    ],
                  ],
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.lang});

  final JourneyStep step;
  final AppLang lang;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final overdue =
        step.isOpen && step.due != null && step.due!.isBefore(DateTime.now());
    return PaperCard(
      accent: overdue ? AsColors.mitti : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(step.title, style: t.titleSmall),
                Text(
                  '${tr(lang, step.sourceKey)} · ${dueLabel(lang, step.due)}',
                  style: t.bodySmall?.copyWith(
                    color: overdue ? AsColors.mitti : null,
                  ),
                ),
              ],
            ),
          ),
          StatusChip(status: step.status, label: tr(lang, step.statusKey)),
        ],
      ),
    );
  }
}
