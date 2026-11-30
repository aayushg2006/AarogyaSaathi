import 'dart:typed_data';

import '../../core/settings.dart';
import '../journey/journey_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/api_client.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../voice/voice_api.dart';
import 'rx_api.dart';

const _groupOrder = ['medicine', 'test', 'follow_up', 'doctor', 'note'];

/// Upload -> read -> side-by-side check. Every high-risk value (medicine name, strength,
/// frequency, test names) needs the patient's tick; unclear values show the fixed
/// "Unable to read" message and are never guessed.
class RxReviewScreen extends ConsumerStatefulWidget {
  const RxReviewScreen.upload({
    super.key,
    required Uint8List this.bytes,
    required String this.filename,
  }) : prescriptionId = null;

  const RxReviewScreen.existing({
    super.key,
    required String this.prescriptionId,
  }) : bytes = null,
       filename = null;

  final Uint8List? bytes;
  final String? filename;
  final String? prescriptionId;

  @override
  ConsumerState<RxReviewScreen> createState() => _RxReviewScreenState();
}

class _RxReviewScreenState extends ConsumerState<RxReviewScreen> {
  final _player = AudioPlayer();
  Prescription? _rx;
  String? _errorKey;
  bool _busy = false;

  bool get _isPdf => widget.filename?.toLowerCase().endsWith('.pdf') ?? false;
  RxApi get _api => ref.read(rxApiProvider);
  AppLang get _lang => ref.read(langProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _errorKey = null;
      _rx = null;
    });
    try {
      final rx = widget.bytes != null
          ? await _api.upload(
              widget.bytes!,
              widget.filename!,
              language: _lang.code,
            )
          : await _api.get(widget.prescriptionId!);
      if (mounted) setState(() => _rx = rx);
    } catch (e) {
      if (mounted) setState(() => _errorKey = _errorFor(e));
    }
  }

  String _errorFor(Object e) => switch (apiErrorCode(e)) {
    'not_a_prescription' => 'rx.err.notRx',
    'unsupported_file_type' || 'file_too_large' => 'rx.err.type',
    'confirm_high_risk_items_first' => 'rx.err.highRisk',
    'key_not_set' => 'voice.keyNotSet',
    _ =>
      e is DioException && e.response == null
          ? 'voice.err.network'
          : 'rx.err.read',
  };

  Future<void> _apply(
    List<(String, String, String?)> changes, {
    bool finalize = false,
  }) async {
    setState(() => _busy = true);
    try {
      final rx = await _api.review(_rx!.id, changes, finalize: finalize);
      if (!mounted) return;
      setState(() => _rx = rx);
      if (finalize) await _offerJourney(rx);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr(_lang, _errorFor(e)))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAllRemaining() async {
    final pending = _rx!.items.where((i) => i.needsCheck).toList();
    final ok = await showConfirmSheet(
      context,
      title: tr(_lang, 'rx.confirmAllTitle'),
      rows: [
        for (final i in pending) (tr(_lang, 'rx.f.${i.key}'), i.shown ?? ''),
      ],
      source: tr(_lang, 'source.prescription'),
      yesLabel: tr(_lang, 'rx.ok'),
      noLabel: tr(_lang, 'confirm.no'),
    );
    if (ok) await _apply([for (final i in pending) (i.id, 'confirm', null)]);
  }

  Future<void> _offerJourney(Prescription rx) async {
    final lang = _lang;
    if (rx.proposals.isNotEmpty) {
      final ok = await showConfirmSheet(
        context,
        title: tr(lang, 'rx.addToJourney'),
        rows: [
          for (final p in rx.proposals)
            (
              tr(lang, 'action.step'),
              [
                p.payload['title'],
                p.payload['description'],
              ].whereType<String>().join(' — '),
            ),
        ],
        source: tr(lang, 'source.prescription'),
        yesLabel: tr(lang, 'confirm.yes'),
        noLabel: tr(lang, 'confirm.no'),
      );
      final voice = ref.read(voiceApiProvider);
      for (final p in rx.proposals) {
        try {
          ok ? await voice.confirm(p.id) : await voice.reject(p.id);
        } catch (_) {}
      }
    }
    if (!mounted) return;
    ref.invalidate(prescriptionsProvider);
    ref.invalidate(journeyProvider);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr(lang, 'rx.saved'))));
    Navigator.of(context).pop();
  }

  Future<void> _edit(RxItem item) async {
    final c = TextEditingController(text: item.shown ?? '');
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr(_lang, 'rx.f.${item.key}')),
        content: TextField(controller: c, autofocus: true, maxLength: 200),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(_lang, 'confirm.no')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, AsSize.minTap),
            ),
            onPressed: () => Navigator.pop(context, c.text.trim()),
            child: Text(tr(_lang, 'rx.ok')),
          ),
        ],
      ),
    );
    if (text != null && text.isNotEmpty) {
      await _apply([(item.id, 'edit', text)]);
    }
  }

  Future<void> _listen() async {
    final rx = _rx;
    if (rx?.explanation == null) return;
    try {
      final wav = await ref
          .read(voiceApiProvider)
          .speak(
            rx!.explanation!,
            rx.explanationLanguage ?? _lang.code,
            speaker: ref.read(settingsProvider).speaker,
            pace: ref.read(settingsProvider).pace,
          );
      await _player.setAudioSource(
        AudioSource.uri(Uri.dataFromBytes(wav, mimeType: 'audio/wav')),
      );
      await _player.play();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final rx = _rx;

    Widget body;
    if (_errorKey != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AsSpace.page),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AsColors.mitti, size: 40),
              const SizedBox(height: AsSpace.md),
              Text(
                tr(lang, _errorKey!),
                style: t.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AsSpace.lg),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(tr(lang, 'confirm.no')),
              ),
            ],
          ),
        ),
      );
    } else if (rx == null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AsSpace.lg),
            Text(tr(lang, 'rx.reading'), style: t.bodyLarge),
          ],
        ),
      );
    } else {
      final groups = <String, List<RxItem>>{};
      for (final i in rx.items) {
        groups.putIfAbsent(i.group, () => []).add(i);
      }
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
          AsSpace.page,
          AsSpace.lg,
          AsSpace.page,
          120,
        ),
        children: [
          if (widget.bytes != null && !_isPdf)
            ClipRRect(
              borderRadius: BorderRadius.circular(AsRadius.md),
              child: InteractiveViewer(
                maxScale: 5,
                child: Image.memory(
                  widget.bytes!,
                  height: 240,
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              ),
            ),
          if (rx.explanation != null) ...[
            const SizedBox(height: AsSpace.lg),
            PaperCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(lang, 'rx.explanation'),
                          style: t.labelSmall?.copyWith(
                            color: AsColors.inkSoft,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: tr(lang, 'rx.listen'),
                        icon: const Icon(
                          Icons.volume_up_outlined,
                          color: AsColors.mor,
                        ),
                        onPressed: _listen,
                      ),
                    ],
                  ),
                  Text(rx.explanation!, style: t.bodyLarge),
                ],
              ),
            ),
          ],
          const SizedBox(height: AsSpace.lg),
          Text(
            tr(lang, 'rx.reviewHint'),
            style: t.bodyMedium?.copyWith(color: AsColors.inkSoft),
          ),
          for (final g in _groupOrder)
            if (groups[g] case final items?) ..._groupSection(g, items, lang),
        ],
      );
    }

    final pending = rx?.items.where((i) => i.needsCheck).length ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'rx.reviewTitle'))),
      body: SafeArea(child: body),
      bottomNavigationBar:
          rx == null ||
              rx.status == 'confirmed' ||
              rx.status == 'partially_confirmed'
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AsSpace.page),
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : (pending > 0
                            ? _confirmAllRemaining
                            : () => _apply(const [], finalize: true)),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          pending > 0
                              ? '${tr(lang, 'rx.allCorrect')} ($pending)'
                              : tr(lang, 'rx.save'),
                        ),
                ),
              ),
            ),
    );
  }

  List<Widget> _groupSection(String group, List<RxItem> items, AppLang lang) {
    if (group != 'medicine') {
      return [
        SectionHeader(tr(lang, 'rx.group.$group')),
        PaperCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AsSpace.lg,
            vertical: AsSpace.sm,
          ),
          child: Column(children: [for (final i in items) _row(i, lang)]),
        ),
      ];
    }
    final byIndex = <int, List<RxItem>>{};
    for (final i in items) {
      byIndex.putIfAbsent(i.index, () => []).add(i);
    }
    return [
      SectionHeader(tr(lang, 'rx.group.medicine')),
      for (final entry in byIndex.entries) ...[
        PaperCard(
          accent: entry.value.any((i) => i.isUnclear) ? AsColors.mitti : null,
          padding: const EdgeInsets.symmetric(
            horizontal: AsSpace.lg,
            vertical: AsSpace.sm,
          ),
          child: Column(children: [for (final i in entry.value) _row(i, lang)]),
        ),
        const SizedBox(height: AsSpace.md),
      ],
    ];
  }

  Widget _row(RxItem item, AppLang lang) {
    final t = Theme.of(context).textTheme;
    final Widget value;
    if (item.isUnclear && item.confirmedText == null) {
      value = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.help_outline, color: AsColors.mitti, size: 20),
          const SizedBox(width: AsSpace.xs),
          Expanded(
            child: Text(
              tr(lang, 'rx.unclear'),
              style: t.bodyMedium?.copyWith(color: AsColors.mitti),
            ),
          ),
        ],
      );
    } else if (item.isAbsent) {
      value = Text(
        tr(lang, 'rx.notWritten'),
        style: t.bodyMedium?.copyWith(color: AsColors.inkFaint),
      );
    } else {
      value = Text(item.shown ?? '', style: t.titleMedium);
    }

    final Widget trailing;
    if (item.status == 'user_edited') {
      trailing = _Tag(
        icon: Icons.edit,
        color: AsColors.neem,
        text: tr(lang, 'rx.edited'),
      );
    } else if (item.reviewed && !item.isUnclear) {
      trailing = _Tag(
        icon: Icons.check_circle,
        color: AsColors.neem,
        text: tr(lang, 'rx.ok'),
      );
    } else if (item.isAbsent) {
      trailing = const SizedBox.shrink();
    } else {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.needsCheck || item.status == 'readable')
            IconButton(
              tooltip: tr(lang, 'rx.ok'),
              icon: const Icon(
                Icons.check_circle_outline,
                color: AsColors.neem,
              ),
              onPressed: _busy
                  ? null
                  : () => _apply([(item.id, 'confirm', null)]),
            ),
          IconButton(
            tooltip: tr(lang, 'rx.edit'),
            icon: const Icon(Icons.edit_outlined, color: AsColors.inkSoft),
            onPressed: _busy ? null : () => _edit(item),
          ),
          if (!item.isUnclear)
            IconButton(
              tooltip: tr(lang, 'rx.markUnclear'),
              icon: const Icon(Icons.flag_outlined, color: AsColors.mitti),
              onPressed: _busy
                  ? null
                  : () => _apply([(item.id, 'unclear', null)]),
            ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AsSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(lang, 'rx.f.${item.key}'),
                  style: t.labelSmall?.copyWith(color: AsColors.inkSoft),
                ),
                value,
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color, size: 18),
      const SizedBox(width: AsSpace.xs),
      Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
      ),
    ],
  );
}
