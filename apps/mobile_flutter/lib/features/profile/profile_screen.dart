import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/config.dart';
import '../../core/settings.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../caregiver/caregiver.dart';
import '../journey/journey_models.dart';

final _profileProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((
  ref,
) async {
  if (!AppConfig.hasSupabase) return null;
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) return null;
  return client
      .from('profiles')
      .select(
        'display_name,age,city,emergency_contact_name,emergency_contact_phone',
      )
      .eq('id', user.id)
      .maybeSingle();
});

/// Settings: my details, language, display, voice, reminders, location, sign out.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _setLang(WidgetRef ref, AppLang lang) async {
    ref.read(langProvider.notifier).set(lang);
    if (!AppConfig.hasSupabase) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      await client
          .from('profiles')
          .update({'preferred_language': lang.code})
          .eq('id', user.id);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final s = ref.watch(settingsProvider);
    final set = ref.read(settingsProvider.notifier);
    final t = Theme.of(context).textTheme;
    final profile = ref.watch(_profileProvider).value;
    final signedIn =
        AppConfig.hasSupabase &&
        Supabase.instance.client.auth.currentUser != null;

    Widget section(String key) => SectionHeader(tr(lang, key));

    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'settings.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AsSpace.page,
          0,
          AsSpace.page,
          AsSpace.xxl,
        ),
        children: [
          if (signedIn) ...[
            section('settings.profile'),
            PaperCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile?['display_name'] as String? ?? '—',
                    style: t.titleLarge,
                  ),
                  Text(
                    [
                      if (profile?['age'] != null)
                        '${profile!['age']} ${tr(lang, 'onb.profile.age').split(' ').first}',
                      if (profile?['city'] != null) profile!['city'] as String,
                    ].join(' · '),
                    style: t.bodyMedium,
                  ),
                  if (profile?['emergency_contact_name'] != null)
                    Text(
                      '${tr(lang, 'onb.profile.ecName')}: ${profile!['emergency_contact_name']} ${profile['emergency_contact_phone'] ?? ''}',
                      style: t.bodySmall,
                    ),
                  const SizedBox(height: AsSpace.md),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final saved = await _editProfile(
                        context,
                        ref,
                        profile ?? const {},
                      );
                      if (saved) {
                        ref.invalidate(_profileProvider);
                        ref.invalidate(firstNameProvider);
                      }
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(tr(lang, 'settings.editProfile')),
                  ),
                ],
              ),
            ),
          ],
          if (signedIn) const FamilySection(),
          const SectionHeader('Language / भाषा'),
          PaperCard(
            padding: const EdgeInsets.symmetric(vertical: AsSpace.xs),
            child: RadioGroup<AppLang>(
              groupValue: lang,
              onChanged: (v) {
                if (v != null) _setLang(ref, v);
              },
              child: Column(
                children: [
                  for (final l in AppLang.values)
                    RadioListTile<AppLang>(value: l, title: Text(l.nativeName)),
                ],
              ),
            ),
          ),
          section('settings.display'),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tr(lang, 'settings.textSize')}: ${(s.textScale * 100).round()}%',
                  style: t.titleSmall,
                ),
                Slider(
                  value: s.textScale,
                  min: 1.0,
                  max: 1.4,
                  divisions: 4,
                  onChanged: (v) => set.update((x) => x.copyWith(textScale: v)),
                ),
                Text('आरोग्य साथी · Aarogya-Saathi', style: t.bodyLarge),
              ],
            ),
          ),
          section('settings.voice'),
          PaperCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AsSpace.lg,
              vertical: AsSpace.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr(lang, 'settings.spoken')),
                  value: s.spokenReplies,
                  onChanged: (v) =>
                      set.update((x) => x.copyWith(spokenReplies: v)),
                ),
                Text(tr(lang, 'settings.speaker'), style: t.titleSmall),
                const SizedBox(height: AsSpace.xs),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'female',
                      label: Text(tr(lang, 'settings.female')),
                    ),
                    ButtonSegment(
                      value: 'male',
                      label: Text(tr(lang, 'settings.male')),
                    ),
                  ],
                  selected: {s.speaker},
                  onSelectionChanged: (v) =>
                      set.update((x) => x.copyWith(speaker: v.first)),
                ),
                const SizedBox(height: AsSpace.md),
                Text(tr(lang, 'settings.pace'), style: t.titleSmall),
                const SizedBox(height: AsSpace.xs),
                SegmentedButton<double>(
                  segments: [
                    ButtonSegment(
                      value: 0.8,
                      label: Text(tr(lang, 'settings.slow')),
                    ),
                    ButtonSegment(
                      value: 0.95,
                      label: Text(tr(lang, 'settings.normal')),
                    ),
                    ButtonSegment(
                      value: 1.15,
                      label: Text(tr(lang, 'settings.fast')),
                    ),
                  ],
                  selected: {s.pace},
                  onSelectionChanged: (v) =>
                      set.update((x) => x.copyWith(pace: v.first)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr(lang, 'settings.handsFree')),
                  value: s.handsFree,
                  onChanged: (v) => set.update((x) => x.copyWith(handsFree: v)),
                ),
                Text(tr(lang, 'settings.pause'), style: t.titleSmall),
                const SizedBox(height: AsSpace.xs),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 3, label: Text('3')),
                    ButtonSegment(value: 5, label: Text('5')),
                    ButtonSegment(value: 7, label: Text('7')),
                  ],
                  selected: {s.pauseSeconds},
                  onSelectionChanged: (v) =>
                      set.update((x) => x.copyWith(pauseSeconds: v.first)),
                ),
                const SizedBox(height: AsSpace.sm),
              ],
            ),
          ),
          section('settings.reminders'),
          PaperCard(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr(lang, 'settings.reminderTime'),
                    style: t.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: s.reminderHour, minute: 0),
                    );
                    if (picked != null) {
                      await set.update(
                        (x) => x.copyWith(reminderHour: picked.hour),
                      );
                    }
                  },
                  child: Text(
                    TimeOfDay(hour: s.reminderHour, minute: 0).format(context),
                  ),
                ),
              ],
            ),
          ),
          section('settings.location'),
          PaperCard(
            padding: const EdgeInsets.symmetric(horizontal: AsSpace.lg),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr(lang, 'settings.useGps')),
              value: s.useGps,
              onChanged: (v) => set.update((x) => x.copyWith(useGps: v)),
            ),
          ),
          const SizedBox(height: AsSpace.lg),
          Text(
            tr(lang, 'settings.about'),
            style: t.bodySmall?.copyWith(color: AsColors.inkSoft),
          ),
          if (signedIn) ...[
            const SizedBox(height: AsSpace.lg),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: Text(tr(lang, 'profile.signOut')),
              // The session gate hears the sign-out and the router returns to onboarding.
              onPressed: () => Supabase.instance.client.auth.signOut(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Edit name / age / city / emergency contact, read back in the confirm sheet before saving.
Future<bool> _editProfile(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> p,
) async {
  final lang = ref.read(langProvider);
  final name = TextEditingController(text: p['display_name'] as String? ?? '');
  final age = TextEditingController(text: p['age']?.toString() ?? '');
  final city = TextEditingController(text: p['city'] as String? ?? '');
  final ecName = TextEditingController(
    text: p['emergency_contact_name'] as String? ?? '',
  );
  final ecPhone = TextEditingController(
    text: (p['emergency_contact_phone'] as String? ?? '').replaceFirst(
      '+91',
      '',
    ),
  );
  final digits = [FilteringTextInputFormatter.digitsOnly];
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AsColors.card,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        AsSpace.page,
        AsSpace.xl,
        AsSpace.page,
        MediaQuery.viewInsetsOf(context).bottom + AsSpace.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (key, c, type, fmt) in [
              (
                'onb.profile.name',
                name,
                TextInputType.name,
                <TextInputFormatter>[],
              ),
              (
                'onb.profile.age',
                age,
                TextInputType.number,
                [...digits, LengthLimitingTextInputFormatter(3)],
              ),
              (
                'onb.profile.city',
                city,
                TextInputType.text,
                <TextInputFormatter>[],
              ),
              (
                'onb.profile.ecName',
                ecName,
                TextInputType.name,
                <TextInputFormatter>[],
              ),
              (
                'onb.profile.ecPhone',
                ecPhone,
                TextInputType.phone,
                [...digits, LengthLimitingTextInputFormatter(10)],
              ),
            ]) ...[
              TextField(
                controller: c,
                keyboardType: type,
                inputFormatters: fmt,
                decoration: InputDecoration(labelText: tr(lang, key)),
              ),
              const SizedBox(height: AsSpace.md),
            ],
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr(lang, 'onb.profile.review')),
            ),
          ],
        ),
      ),
    ),
  );
  if (ok != true || !context.mounted) return false;
  final ageVal = int.tryParse(age.text.trim());
  final phone = ecPhone.text.trim();
  if (name.text.trim().isEmpty ||
      ageVal == null ||
      ageVal < 1 ||
      ageVal > 120 ||
      (phone.isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(phone))) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr(lang, 'onb.err.age'))));
    return false;
  }
  final confirmed = await showConfirmSheet(
    context,
    title: tr(lang, 'confirm.title'),
    rows: [
      (tr(lang, 'onb.profile.name'), name.text.trim()),
      (tr(lang, 'onb.profile.age'), '$ageVal'),
      if (city.text.trim().isNotEmpty)
        (tr(lang, 'onb.profile.city'), city.text.trim()),
      if (ecName.text.trim().isNotEmpty)
        (tr(lang, 'onb.profile.ecName'), ecName.text.trim()),
      if (phone.isNotEmpty) (tr(lang, 'onb.profile.ecPhone'), '+91 $phone'),
    ],
    source: tr(lang, 'source.you'),
    yesLabel: tr(lang, 'confirm.yes'),
    noLabel: tr(lang, 'confirm.no'),
  );
  if (!confirmed) return false;
  try {
    final client = Supabase.instance.client;
    await client
        .from('profiles')
        .update({
          'display_name': name.text.trim(),
          'age': ageVal,
          'city': city.text.trim().isEmpty ? null : city.text.trim(),
          'emergency_contact_name': ecName.text.trim().isEmpty
              ? null
              : ecName.text.trim(),
          'emergency_contact_phone': phone.isEmpty ? null : '+91$phone',
        })
        .eq('id', client.auth.currentUser!.id);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'settings.saved'))));
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'onb.err.save'))));
    }
    return false;
  }
}
