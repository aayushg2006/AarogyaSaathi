import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/session_provider.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';

/// Short profile after sign-in: name, age, city, optional emergency contact.
/// Everything is read back in the confirm sheet before it is saved.
/// TODO(Phase 2): fill each field by voice (mic -> /voice/transcribe).
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _city = TextEditingController();
  final _ecName = TextEditingController();
  final _ecPhone = TextEditingController();
  bool _busy = false;
  String? _errorKey;

  @override
  void dispose() {
    for (final c in [_name, _age, _city, _ecName, _ecPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _review() async {
    final lang = ref.read(langProvider);
    final name = _name.text.trim();
    final age = int.tryParse(_age.text.trim());
    final ecPhone = _ecPhone.text.trim();
    if (name.isEmpty) return setState(() => _errorKey = 'onb.err.name');
    if (age == null || age < 1 || age > 120) {
      return setState(() => _errorKey = 'onb.err.age');
    }
    if (ecPhone.isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(ecPhone)) {
      return setState(() => _errorKey = 'onb.err.phone');
    }
    setState(() => _errorKey = null);

    final rows = <(String, String)>[
      (tr(lang, 'onb.profile.name'), name),
      (tr(lang, 'onb.profile.age'), '$age'),
      if (_city.text.trim().isNotEmpty)
        (tr(lang, 'onb.profile.city'), _city.text.trim()),
      if (_ecName.text.trim().isNotEmpty)
        (tr(lang, 'onb.profile.ecName'), _ecName.text.trim()),
      if (ecPhone.isNotEmpty) (tr(lang, 'onb.profile.ecPhone'), '+91 $ecPhone'),
    ];
    final ok = await showConfirmSheet(
      context,
      title: tr(lang, 'confirm.title'),
      rows: rows,
      source: tr(lang, 'source.you'),
      yesLabel: tr(lang, 'confirm.yes'),
      noLabel: tr(lang, 'confirm.no'),
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final client = Supabase.instance.client;
      await client
          .from('profiles')
          .update({
            'display_name': name,
            'age': age,
            'city': _city.text.trim().isEmpty ? null : _city.text.trim(),
            'emergency_contact_name': _ecName.text.trim().isEmpty
                ? null
                : _ecName.text.trim(),
            'emergency_contact_phone': ecPhone.isEmpty ? null : '+91$ecPhone',
            'preferred_language': lang.code,
            'onboarded_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', client.auth.currentUser!.id);
      await ref.read(sessionGateProvider).refresh();
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'onb.err.save');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String labelKey,
    TextEditingController c, {
    TextInputType? type,
    List<TextInputFormatter>? fmt,
  }) {
    final lang = ref.watch(langProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: AsSpace.lg),
      child: TextField(
        controller: c,
        keyboardType: type,
        inputFormatters: fmt,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: tr(lang, labelKey)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'onb.profile.title'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AsSpace.page),
          children: [
            Text(
              tr(lang, 'onb.profile.sub'),
              style: t.bodyMedium?.copyWith(color: AsColors.inkSoft),
            ),
            const SizedBox(height: AsSpace.xl),
            _field('onb.profile.name', _name),
            _field(
              'onb.profile.age',
              _age,
              type: TextInputType.number,
              fmt: [...digits, LengthLimitingTextInputFormatter(3)],
            ),
            _field('onb.profile.city', _city),
            _field('onb.profile.ecName', _ecName),
            _field(
              'onb.profile.ecPhone',
              _ecPhone,
              type: TextInputType.phone,
              fmt: [...digits, LengthLimitingTextInputFormatter(10)],
            ),
            if (_errorKey != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AsSpace.md),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AsColors.mitti),
                    const SizedBox(width: AsSpace.sm),
                    Expanded(
                      child: Text(
                        tr(lang, _errorKey!),
                        style: t.bodyMedium?.copyWith(color: AsColors.mitti),
                      ),
                    ),
                  ],
                ),
              ),
            FilledButton(
              onPressed: _busy ? null : _review,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr(lang, 'onb.profile.review')),
            ),
          ],
        ),
      ),
    );
  }
}
