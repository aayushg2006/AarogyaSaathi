import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';

/// Phone OTP sign-in: number -> 6-digit SMS code. Indian numbers only (+91).
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _errorKey;

  String get _e164 => '+91${_phone.text.trim()}';

  @override
  void dispose() {
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(_phone.text.trim())) {
      setState(() => _errorKey = 'onb.err.phone');
      return;
    }
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithOtp(phone: _e164);
      if (mounted) setState(() => _codeSent = true);
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'onb.err.send');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (!RegExp(r'^\d{6}$').hasMatch(_otp.text.trim())) {
      setState(() => _errorKey = 'onb.err.otp');
      return;
    }
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      // On success the auth listener in SessionGate moves the router on.
      await Supabase.instance.client.auth.verifyOTP(
        phone: _e164,
        token: _otp.text.trim(),
        type: OtpType.sms,
      );
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'onb.err.otp');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(lang, _codeSent ? 'onb.otp.title' : 'onb.phone.title')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AsSpace.page),
          children: [
            if (!_codeSent) ...[
              Text(
                tr(lang, 'onb.phone.sub'),
                style: t.bodyLarge?.copyWith(color: AsColors.inkSoft),
              ),
              const SizedBox(height: AsSpace.xl),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                style: t.headlineSmall,
                decoration: InputDecoration(
                  // Always visible (prefixText only shows while focused).
                  prefixIcon: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AsSpace.md),
                    child: Text('+91', style: t.headlineSmall),
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 0,
                    minHeight: 0,
                  ),
                  hintText: tr(lang, 'onb.phone.hint'),
                ),
                onSubmitted: (_) => _sendCode(),
              ),
            ] else ...[
              Text(
                '${tr(lang, 'onb.otp.sentTo')} +91 ${_phone.text.trim()}',
                style: t.bodyLarge,
              ),
              const SizedBox(height: AsSpace.xl),
              TextField(
                controller: _otp,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: t.headlineSmall?.copyWith(letterSpacing: 8),
                decoration: const InputDecoration(hintText: '------'),
                onSubmitted: (_) => _verify(),
              ),
            ],
            if (_errorKey != null) ...[
              const SizedBox(height: AsSpace.md),
              Row(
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
            ],
            const SizedBox(height: AsSpace.xl),
            FilledButton(
              onPressed: _busy ? null : (_codeSent ? _verify : _sendCode),
              child: _busy
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      tr(lang, _codeSent ? 'onb.otp.verify' : 'onb.phone.send'),
                    ),
            ),
            if (_codeSent) ...[
              const SizedBox(height: AsSpace.sm),
              TextButton(
                onPressed: _busy ? null : _sendCode,
                child: Text(tr(lang, 'onb.otp.resend')),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _codeSent = false;
                        _otp.clear();
                        _errorKey = null;
                      }),
                child: Text(tr(lang, 'onb.otp.change')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
