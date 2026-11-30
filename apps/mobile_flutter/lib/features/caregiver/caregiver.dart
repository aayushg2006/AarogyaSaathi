import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../journey/journey_models.dart';

class CareLink {
  CareLink.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      patientId = j['patient_id'] as String,
      status = j['status'] as String,
      patientName = j['patient_name'] as String?,
      caregiverName = j['caregiver_name'] as String?,
      permissions = Map<String, dynamic>.from(
        j['permissions'] as Map? ?? const {},
      );

  final String id;
  final String patientId;
  final String status; // pending | active
  final String? patientName;
  final String? caregiverName;
  final Map<String, dynamic> permissions;
}

class CareLinks {
  const CareLinks(this.myHelpers, this.iHelp);
  final List<CareLink> myHelpers;
  final List<CareLink> iHelp;
}

final careLinksProvider = FutureProvider.autoDispose<CareLinks>((ref) async {
  if (!AppConfig.hasSupabase) return const CareLinks([], []);
  final r = await ref
      .watch(apiClientProvider)
      .get<Map<String, dynamic>>('/api/v1/caregivers');
  List<CareLink> parse(String k) => [
    for (final x in (r.data![k] as List))
      CareLink.fromJson(Map<String, dynamic>.from(x as Map)),
  ];
  return CareLinks(parse('my_helpers'), parse('i_help'));
});

/// Which journey the Safar tab shows: null = mine, otherwise a patient I help (read-only).
class ViewingNotifier extends Notifier<CareLink?> {
  @override
  CareLink? build() => null;
  void view(CareLink? link) => state = link;
}

final viewingProvider = NotifierProvider<ViewingNotifier, CareLink?>(
  ViewingNotifier.new,
);

final familyJourneyProvider = FutureProvider.autoDispose
    .family<List<JourneyStep>, String>((ref, patientId) async {
      final r = await ref
          .watch(apiClientProvider)
          .get<Map<String, dynamic>>(
            '/api/v1/journeys/current',
            queryParameters: {'patient_id': patientId},
          );
      return [
        for (final s in (r.data!['steps'] as List))
          JourneyStep.fromJson(Map<String, dynamic>.from(s as Map)),
      ];
    });

/// Settings section: invite (choose what they see), list helpers with remove, join by code.
class FamilySection extends ConsumerWidget {
  const FamilySection({super.key});

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final lang = ref.read(langProvider);
    final perms = {'journey': true, 'reminders': true, 'documents': false};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AsColors.card,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AsSpace.page),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(lang, 'family.invite.what'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final k in perms.keys)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr(lang, 'family.perm.$k')),
                    value: perms[k]!,
                    onChanged: (v) => setSheet(() => perms[k] = v),
                  ),
                const SizedBox(height: AsSpace.sm),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(tr(lang, 'family.makeCode')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final r = await ref
          .read(apiClientProvider)
          .post<Map<String, dynamic>>(
            '/api/v1/caregivers/invite',
            data: {'permissions': perms},
          );
      final code = r.data!['code'] as String;
      ref.invalidate(careLinksProvider);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr(lang, 'family.code')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                code,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  letterSpacing: 8,
                  color: AsColors.neel,
                ),
              ),
              const SizedBox(height: AsSpace.md),
              Text(tr(lang, 'family.codeValid'), textAlign: TextAlign.center),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: code)),
              child: const Text('Copy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(96, AsSize.minTap),
              ),
              onPressed: () => Navigator.pop(context),
              child: Text(tr(lang, 'rx.ok')),
            ),
          ],
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr(lang, 'voice.err.network'))));
      }
    }
  }

  Future<void> _join(BuildContext context, WidgetRef ref, String code) async {
    final lang = ref.read(langProvider);
    try {
      await ref
          .read(apiClientProvider)
          .post<void>('/api/v1/caregivers/accept', data: {'code': code.trim()});
      ref.invalidate(careLinksProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr(lang, 'family.joined'))));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr(lang, 'family.badCode'))));
      }
    }
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref, CareLink l) async {
    final lang = ref.read(langProvider);
    final ok = await showConfirmSheet(
      context,
      title: tr(lang, 'family.revoke'),
      rows: [
        (
          tr(lang, 'family.myHelpers'),
          l.caregiverName ?? tr(lang, 'family.pending'),
        ),
      ],
      source: tr(lang, 'source.you'),
      yesLabel: tr(lang, 'confirm.yes'),
      noLabel: tr(lang, 'confirm.no'),
    );
    if (!ok) return;
    try {
      await ref
          .read(apiClientProvider)
          .patch<void>(
            '/api/v1/caregivers/${l.id}',
            data: {'status': 'revoked'},
          );
      ref.invalidate(careLinksProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr(lang, 'family.revoked'))));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final links = ref.watch(careLinksProvider).value ?? const CareLinks([], []);
    final code = TextEditingController();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(tr(lang, 'family.title')),
        PaperCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: () => _invite(context, ref),
                icon: const Icon(Icons.group_add_outlined),
                label: Text(tr(lang, 'family.invite')),
              ),
              if (links.myHelpers.isNotEmpty) ...[
                const SizedBox(height: AsSpace.md),
                Text(tr(lang, 'family.myHelpers'), style: t.titleSmall),
                for (final l in links.myHelpers)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.person_outline,
                      color: AsColors.neel,
                    ),
                    title: Text(
                      l.status == 'active'
                          ? (l.caregiverName ?? tr(lang, 'family.someone'))
                          : tr(lang, 'family.pending'),
                    ),
                    subtitle: Text(
                      [
                        for (final k in ['journey', 'reminders', 'documents'])
                          if (l.permissions[k] == true)
                            tr(lang, 'family.perm.$k'),
                      ].join(' · '),
                    ),
                    trailing: TextButton(
                      onPressed: () => _revoke(context, ref, l),
                      child: Text(tr(lang, 'family.revoke')),
                    ),
                  ),
              ],
              const SizedBox(height: AsSpace.md),
              Text(tr(lang, 'family.enterCode'), style: t.titleSmall),
              const SizedBox(height: AsSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: code,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: const InputDecoration(hintText: '------'),
                    ),
                  ),
                  const SizedBox(width: AsSpace.sm),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(96, AsSize.minTap),
                    ),
                    onPressed: () => _join(context, ref, code.text),
                    child: Text(tr(lang, 'family.join')),
                  ),
                ],
              ),
              if (links.iHelp.isNotEmpty) ...[
                const SizedBox(height: AsSpace.md),
                Text(tr(lang, 'family.iHelp'), style: t.titleSmall),
                for (final l in links.iHelp)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.favorite_outline,
                      color: AsColors.mitti,
                    ),
                    title: Text(l.patientName ?? tr(lang, 'family.someone')),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
