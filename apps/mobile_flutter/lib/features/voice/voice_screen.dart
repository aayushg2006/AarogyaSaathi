import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';

enum VoicePhase { idle, listening, transcribing, review }

/// Full-screen voice turn: speak -> see transcript -> edit -> send.
/// The transcript is ALWAYS shown and editable before anything is saved (PRD 5.5).
///
/// TODO(T-V1): record 16 kHz mono WAV with `record` (AudioEncoder.wav, sampleRate 16000, numChannels 1),
///   POST /api/v1/voice/transcribe (Mode A). Show provider badge when is_fallback.
/// TODO(T-V3): Mode B — GET /api/v1/voice/session, stream PCM16 to Wispr Flow client WebSocket.
class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  VoicePhase _phase = VoicePhase.idle;
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _phase = switch (_phase) {
        VoicePhase.idle || VoicePhase.review => VoicePhase.listening,
        VoicePhase.listening => VoicePhase.review,
        VoicePhase.transcribing => VoicePhase.transcribing,
      };
      if (_phase == VoicePhase.review && _text.text.isEmpty) {
        _text.text =
            'Thyroid Profile kahan karwa sakti hoon?'; // placeholder until T-V1
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final listening = _phase == VoicePhase.listening;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        title: Text(lang.nativeName, style: t.labelMedium),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AsSpace.page),
          child: Column(
            children: [
              const Spacer(),
              Text(
                listening
                    ? tr(lang, 'mic.listening')
                    : tr(lang, 'mic.ask.example'),
                style: t.headlineSmall?.copyWith(
                  color: listening ? AsColors.ink : AsColors.inkSoft,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AsSpace.xxl),
              Semantics(
                button: true,
                label: listening ? 'Stop recording' : 'Start recording',
                child: GestureDetector(
                  onTap: _toggle,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: listening ? 120 : 104,
                    height: listening ? 120 : 104,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: listening ? AsColors.haldi : AsColors.neel,
                      border: Border.all(
                        color: listening
                            ? AsColors.haldiTint
                            : AsColors.neelTint,
                        width: 8,
                      ),
                    ),
                    child: Icon(
                      listening ? Icons.stop_rounded : Icons.mic_none_rounded,
                      size: 48,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (_phase == VoicePhase.review) ...[
                TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  style: t.bodyLarge,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.edit_outlined),
                  ),
                ),
                const SizedBox(height: AsSpace.md),
                FilledButton(
                  onPressed: () {}, // TODO(T-C1): POST /api/v1/chat
                  child: const Text('Send'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
