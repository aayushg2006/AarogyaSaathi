import 'dart:async';
import '../../core/settings.dart';
import '../../core/location.dart';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/api_client.dart';
import '../../core/audio_bytes.dart';
import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import 'voice_api.dart';

enum VoicePhase { idle, listening, transcribing, review, thinking }

enum ActionState { open, saved, rejected }

/// One exchange shown as cards (not chat bubbles): what you said, then the reply.
class _Exchange {
  _Exchange(this.userText);
  final String userText;
  ChatReply? reply;
  ActionState actionState = ActionState.open;
}

/// Full-screen voice turn: speak -> see transcript -> correct -> send -> hear reply.
/// The transcript is ALWAYS shown and editable before anything is sent.
/// Proposed changes are saved only after a tap on "Haan, save karein" or a spoken "haan".
class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  static const _maxClip = Duration(seconds: 30); // Sarvam REST limit
  // Pause that ends a turn comes from Settings (3 / 5 / 7 s).
  Duration get _endOfTurnSilence =>
      Duration(seconds: ref.read(settingsProvider).pauseSeconds);
  static const _noSpeechTimeout = Duration(
    seconds: 10,
  ); // stop if nobody speaks
  // Speech = this many dB above the room's background level (learned per turn).
  static const _speechAboveFloorDb = 10.0;
  static const _warmup = Duration(milliseconds: 600); // learn the floor first

  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  final _tts = FlutterTts();
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _conversationId = newConversationId();
  final _exchanges = <_Exchange>[];

  VoicePhase _phase = VoicePhase.idle;
  String? _errorKey;
  Timer? _clipTimer;
  StreamSubscription<Amplitude>? _levels;
  DateTime _listenStartedAt = DateTime.now();
  DateTime? _lastVoiceAt;
  double? _noiseFloor;
  double _level = 0; // 0..1 for the level bar

  /// Hands-free: the mic opens on arrival and again after each spoken reply.
  /// Turned off when the patient starts typing.
  late bool _handsFree = ref.read(settingsProvider).handsFree;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (AppConfig.hasSupabase && _handsFree) _startListening();
    });
  }

  @override
  void dispose() {
    _clipTimer?.cancel();
    _levels?.cancel();
    _recorder.dispose();
    _player.dispose();
    _tts.stop();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  VoiceApi get _api => ref.read(voiceApiProvider);
  AppLang get _lang => ref.read(langProvider);

  void _fail(String key) {
    if (!mounted) return;
    setState(() {
      _errorKey = key;
      _phase = _text.text.trim().isEmpty ? VoicePhase.idle : VoicePhase.review;
    });
  }

  String _errorKeyFor(Object e) {
    final code = apiErrorCode(e);
    if (code == 'key_not_set') return 'voice.keyNotSet';
    if (e is DioException && e.response == null) return 'voice.err.network';
    return 'voice.err.heard';
  }

  // ---------- recording ----------
  Future<void> _toggleMic() async {
    if (_phase == VoicePhase.listening) {
      return _finishTurn(send: true); // manual stop: send right away
    }
    if (_phase == VoicePhase.transcribing || _phase == VoicePhase.thinking) {
      return;
    }
    _handsFree = true;
    await _startListening();
  }

  Future<void> _startListening() async {
    if (!mounted || _phase == VoicePhase.listening) return;
    await _player.stop();
    await _tts.stop();
    if (!await _recorder.hasPermission()) return _fail('voice.err.mic');
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
        noiseSuppress: true,
      ),
      path: await newRecordingPath(),
    );
    _listenStartedAt = DateTime.now();
    _lastVoiceAt = null;
    _noiseFloor = null;
    _level = 0;
    _clipTimer = Timer(_maxClip, () => _finishTurn(send: true));
    _levels = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 200))
        .listen(_onLevel);
    if (!mounted) return;
    setState(() {
      _phase = VoicePhase.listening;
      _errorKey = null;
    });
  }

  /// Ends the turn after a 5 s pause in speech, or gives up if nobody speaks.
  /// The threshold adapts to the room: phones report very different dBFS
  /// levels for "silence", so a fixed number never ended the turn on device.
  void _onLevel(Amplitude a) {
    if (_phase != VoicePhase.listening) return;
    final now = DateTime.now();
    final cur = a.current.isFinite ? a.current.clamp(-100.0, 0.0) : -100.0;
    final floor = _noiseFloor;
    // The floor follows quiet moments immediately and drifts up only very slowly.
    _noiseFloor = floor == null || cur < floor
        ? cur
        : floor + (cur - floor) * 0.01;
    final above = cur - _noiseFloor!;
    if (mounted) setState(() => _level = (above / 30).clamp(0.0, 1.0));
    if (now.difference(_listenStartedAt) < _warmup) return;
    if (above > _speechAboveFloorDb) _lastVoiceAt = now;
    final lastVoice = _lastVoiceAt;
    if (lastVoice != null && now.difference(lastVoice) >= _endOfTurnSilence) {
      _finishTurn(send: true);
    } else if (lastVoice == null &&
        now.difference(_listenStartedAt) >= _noSpeechTimeout) {
      _finishTurn(send: false);
    }
  }

  Future<void> _finishTurn({required bool send}) async {
    if (_phase != VoicePhase.listening) return;
    _clipTimer?.cancel();
    await _levels?.cancel();
    _levels = null;
    if (!send) {
      await _recorder.cancel();
      if (mounted) setState(() => _phase = VoicePhase.idle);
      return;
    }
    setState(() => _phase = VoicePhase.transcribing);
    try {
      final path = await _recorder.stop();
      if (path == null) return _fail('voice.err.heard');
      final Uint8List wav = await readRecording(path);
      final t = await _api.transcribe(
        wav,
        language: _lang.code,
        conversationId: _conversationId,
      );
      if (!mounted) return;
      if (t.text.trim().isEmpty) return _fail('voice.err.heard');
      _text.text = t.text.trim();
      // Reply in the language that was actually spoken, not the profile default.
      await _send(language: t.language);
    } catch (e) {
      _fail(_errorKeyFor(e));
    }
  }

  void _stopHandsFree() {
    _handsFree = false;
    if (_phase == VoicePhase.listening) _finishTurn(send: false);
  }

  // ---------- conversation ----------
  /// [language] is the spoken language from the transcript; typed messages
  /// leave it null and the server picks it from the text.
  Future<void> _send({String? language}) async {
    final message = _text.text.trim();
    if (message.isEmpty || _phase == VoicePhase.thinking) return;
    final ex = _Exchange(message);
    setState(() {
      _exchanges.add(ex);
      _text.clear();
      _phase = VoicePhase.thinking;
      _errorKey = null;
    });
    _scrollToEnd();
    try {
      // Location (if already allowed) lets "kahan karwaun?" answer with real nearby places.
      final here = await ref.read(locationProvider.notifier).quietPoint();
      final reply = await _api.chat(
        message,
        conversationId: _conversationId,
        language: language,
        lat: here?.lat,
        lng: here?.lng,
      );
      if (!mounted) return;
      setState(() {
        ex.reply = reply;
        _markPreviousProposal(reply.kind);
        _phase = VoicePhase.idle;
      });
      _scrollToEnd();
      if (ref.read(settingsProvider).spokenReplies) {
        await _speak(reply.text, reply.language);
      }
      // Keep the conversation going hands-free, except after an emergency notice.
      if (mounted && _handsFree && reply.kind != 'emergency') {
        await _startListening();
      }
    } catch (e) {
      if (mounted) setState(() => _exchanges.remove(ex));
      _text.text = message;
      _fail(_errorKeyFor(e));
    }
  }

  void _markPreviousProposal(String kind) {
    if (kind != 'confirmed' && kind != 'rejected') return;
    for (final ex in _exchanges.reversed.skip(1)) {
      if ((ex.reply?.actions.isNotEmpty ?? false) &&
          ex.actionState == ActionState.open) {
        ex.actionState = kind == 'confirmed'
            ? ActionState.saved
            : ActionState.rejected;
      }
    }
  }

  Future<void> _answerByTap(_Exchange ex, bool yes) async {
    if (_phase == VoicePhase.listening) await _finishTurn(send: false);
    try {
      for (final a in ex.reply!.actions) {
        yes ? await _api.confirm(a.id) : await _api.reject(a.id);
      }
      if (mounted) {
        setState(
          () => ex.actionState = yes ? ActionState.saved : ActionState.rejected,
        );
      }
    } catch (e) {
      _fail(_errorKeyFor(e));
    }
  }

  // ---------- speech out ----------
  /// Completes when playback ends, so listening never hears our own voice.
  Future<void> _speak(String text, String language) async {
    try {
      final s = ref.read(settingsProvider);
      final wav = await _api.speak(
        text,
        language,
        speaker: s.speaker,
        pace: s.pace,
      );
      await _player.setAudioSource(
        AudioSource.uri(Uri.dataFromBytes(wav, mimeType: 'audio/wav')),
      );
      await _player.play(); // returns when playback completes or is stopped
    } catch (_) {
      // On-device voice as a fallback; the text is always on screen anyway.
      try {
        await _tts.awaitSpeakCompletion(true);
        await _tts.setLanguage(switch (language) {
          'mr' => 'mr-IN',
          'en' => 'en-IN',
          _ => 'hi-IN',
        });
        await _tts.speak(text);
      } catch (_) {}
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final listening = _phase == VoicePhase.listening;
    final busy =
        _phase == VoicePhase.transcribing || _phase == VoicePhase.thinking;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        title: Text(lang.nativeName, style: t.labelMedium),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!AppConfig.hasSupabase)
              Padding(
                padding: const EdgeInsets.all(AsSpace.page),
                child: Text(
                  tr(lang, 'voice.keyNotSet'),
                  style: t.bodyMedium?.copyWith(color: AsColors.mitti),
                ),
              ),
            Expanded(
              child: _exchanges.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AsSpace.page),
                        child: Text(
                          tr(lang, 'mic.ask.example'),
                          style: t.headlineSmall?.copyWith(
                            color: AsColors.inkSoft,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: _scroll,
                      padding: const EdgeInsets.all(AsSpace.page),
                      itemCount: _exchanges.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AsSpace.lg),
                      itemBuilder: (_, i) => _ExchangeView(
                        exchange: _exchanges[i],
                        lang: lang,
                        onReplay: (r) => _speak(r.text, r.language),
                        onAnswer: (yes) => _answerByTap(_exchanges[i], yes),
                      ),
                    ),
            ),
            _Composer(
              lang: lang,
              phase: _phase,
              controller: _text,
              errorKey: _errorKey,
              onSend: busy || listening ? null : () => _send(),
              onTyping: _stopHandsFree,
              level: _level,
            ),
            Padding(
              padding: const EdgeInsets.only(
                bottom: AsSpace.lg,
                top: AsSpace.sm,
              ),
              child: Semantics(
                button: true,
                label: listening ? 'Stop recording' : 'Start recording',
                child: GestureDetector(
                  onTap: busy ? null : _toggleMic,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: listening ? AsSize.micButton + 16 : AsSize.micButton,
                    height: listening
                        ? AsSize.micButton + 16
                        : AsSize.micButton,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: listening ? AsColors.haldi : AsColors.neel,
                      border: Border.all(
                        color: listening
                            ? AsColors.haldiTint
                            : AsColors.neelTint,
                        width: 6,
                      ),
                    ),
                    child: busy
                        ? const Padding(
                            padding: EdgeInsets.all(AsSpace.xl),
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            listening
                                ? Icons.stop_rounded
                                : Icons.mic_none_rounded,
                            size: 36,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.lang,
    required this.phase,
    required this.controller,
    required this.errorKey,
    required this.onSend,
    required this.onTyping,
    required this.level,
  });

  final AppLang lang;
  final VoicePhase phase;
  final TextEditingController controller;
  final String? errorKey;
  final VoidCallback? onSend;
  final VoidCallback onTyping;
  final double level;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final status = switch (phase) {
      VoicePhase.listening => tr(lang, 'mic.listening'),
      VoicePhase.transcribing => tr(lang, 'voice.transcribing'),
      VoicePhase.thinking => tr(lang, 'voice.thinking'),
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AsSpace.page,
        AsSpace.md,
        AsSpace.page,
        0,
      ),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AsColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AsSpace.sm),
              child: Text(
                status,
                style: t.bodyMedium?.copyWith(color: AsColors.inkSoft),
              ),
            ),
          if (phase == VoicePhase.listening)
            Padding(
              padding: const EdgeInsets.only(bottom: AsSpace.sm),
              child: Semantics(
                label: 'Voice level',
                child: LinearProgressIndicator(
                  value: level,
                  minHeight: 4,
                  color: AsColors.neel,
                  backgroundColor: AsColors.sunken,
                ),
              ),
            ),
          if (errorKey != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AsSpace.sm),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AsColors.mitti,
                    size: 20,
                  ),
                  const SizedBox(width: AsSpace.sm),
                  Expanded(
                    child: Text(
                      tr(lang, errorKey!),
                      style: t.bodyMedium?.copyWith(color: AsColors.mitti),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  style: t.bodyLarge,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend?.call(),
                  onTap: onTyping,
                  decoration: InputDecoration(
                    hintText: tr(
                      lang,
                      phase == VoicePhase.review
                          ? 'voice.editHint'
                          : 'voice.typeHint',
                    ),
                    prefixIcon: const Icon(Icons.edit_outlined),
                  ),
                ),
              ),
              const SizedBox(width: AsSpace.sm),
              // The theme's buttons are full-width (Size.fromHeight); inside a Row
              // that is infinite, so give this one a finite minimum size.
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(AsSize.minTap * 1.6, AsSize.minTap),
                ),
                onPressed: onSend,
                child: Text(tr(lang, 'voice.send')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExchangeView extends StatelessWidget {
  const _ExchangeView({
    required this.exchange,
    required this.lang,
    required this.onReplay,
    required this.onAnswer,
  });

  final _Exchange exchange;
  final AppLang lang;
  final void Function(ChatReply) onReplay;
  final void Function(bool yes) onAnswer;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final reply = exchange.reply;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(lang, 'voice.you'),
          style: t.labelSmall?.copyWith(color: AsColors.inkSoft),
        ),
        const SizedBox(height: AsSpace.xs),
        Text(exchange.userText, style: t.bodyLarge),
        const SizedBox(height: AsSpace.md),
        if (reply == null)
          const LinearProgressIndicator(minHeight: 2)
        else if (reply.kind == 'emergency')
          EmergencyBanner(
            message: reply.text,
            callLabel: tr(lang, 'emergency.call'),
            onCall: () => launchUrl(Uri(scheme: 'tel', path: '112')),
          )
        else
          PaperCard(
            accent: reply.kind == 'treatment_redirect' ? AsColors.mitti : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(lang, 'voice.saathi'),
                        style: t.labelSmall?.copyWith(color: AsColors.inkSoft),
                      ),
                    ),
                    IconButton(
                      tooltip: tr(lang, 'voice.replay'),
                      icon: const Icon(
                        Icons.volume_up_outlined,
                        color: AsColors.mor,
                      ),
                      onPressed: () => onReplay(reply),
                    ),
                  ],
                ),
                Text(reply.text, style: t.bodyLarge),
                if (reply.actions.isNotEmpty) ...[
                  const SizedBox(height: AsSpace.md),
                  for (final a in reply.actions)
                    _ActionRow(action: a, lang: lang),
                  const SizedBox(height: AsSpace.sm),
                  switch (exchange.actionState) {
                    ActionState.open => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed: () => onAnswer(true),
                          child: Text(tr(lang, 'confirm.yes')),
                        ),
                        const SizedBox(height: AsSpace.sm),
                        OutlinedButton(
                          onPressed: () => onAnswer(false),
                          child: Text(tr(lang, 'confirm.no')),
                        ),
                        const SizedBox(height: AsSpace.xs),
                        Text(
                          tr(lang, 'voice.sayHaan'),
                          style: t.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                    ActionState.saved => _Outcome(
                      icon: Icons.check_circle,
                      color: AsColors.neem,
                      text: tr(lang, 'voice.saved'),
                    ),
                    ActionState.rejected => _Outcome(
                      icon: Icons.cancel_outlined,
                      color: AsColors.inkSoft,
                      text: tr(lang, 'voice.notSaved'),
                    ),
                  },
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.action, required this.lang});

  final ProposedAction action;
  final AppLang lang;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = action.payload;
    final (labelKey, value) = switch (action.type) {
      'create_journey_step' => (
        'action.step',
        [p['title'], p['due_date']].whereType<String>().join(' · '),
      ),
      'update_step_status' => (
        'action.status',
        '${p['step_title']} → ${tr(lang, _statusKey(p['status'] as String?))}'
            '${p['new_due_date'] != null ? ' · ${p['new_due_date']}' : ''}',
      ),
      'create_reminder' => (
        'action.reminder',
        '${p['title']} · ${(p['scheduled_at'] as String).replaceFirst('T', ' ')}',
      ),
      'update_profile' => ('action.profile', '${p['field']}: ${p['value']}'),
      _ => ('confirm.title', action.type),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AsSpace.sm),
      child: Container(
        padding: const EdgeInsets.all(AsSpace.md),
        decoration: BoxDecoration(
          color: AsColors.sunken,
          borderRadius: BorderRadius.circular(AsRadius.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(lang, labelKey),
              style: t.labelSmall?.copyWith(color: AsColors.inkSoft),
            ),
            Text(value, style: t.titleMedium),
          ],
        ),
      ),
    );
  }

  static String _statusKey(String? s) => switch (s) {
    'completed' => 'status.done',
    'postponed' => 'status.postponed',
    'not_applicable' => 'status.notApplicable',
    _ => 'status.pending',
  };
}

class _Outcome extends StatelessWidget {
  const _Outcome({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: color),
      const SizedBox(width: AsSpace.sm),
      Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
      ),
    ],
  );
}
