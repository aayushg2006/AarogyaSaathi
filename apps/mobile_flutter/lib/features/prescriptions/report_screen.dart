import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/api_client.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../journey/journey_models.dart';
import '../voice/voice_api.dart';
import 'rx_api.dart';

/// A lab report: what it is and which tests it covers — never what the values mean.
/// After upload, matching open steps are offered as "mark done + attach" (confirm sheet).
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen.upload({
    super.key,
    required Uint8List this.bytes,
    required String this.filename,
  }) : documentId = null;

  const ReportScreen.existing({super.key, required String this.documentId})
    : bytes = null,
      filename = null;

  final Uint8List? bytes;
  final String? filename;
  final String? documentId;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  String? _explanation;
  List<String> _tests = const [];
  DateTime? _date;
  String? _id;
  String? _errorKey;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = ref.read(rxApiProvider);
    try {
      if (widget.bytes != null) {
        final r = await api.uploadReport(
          widget.bytes!,
          widget.filename!,
          language: ref.read(langProvider).code,
        );
        if (!mounted) return;
        setState(() {
          _id = r.id;
          _explanation = r.explanation;
          _tests = r.tests;
          _date = r.docDate;
          _loading = false;
        });
        await _offerSteps(r.proposals);
      } else {
        final d = await api.get(widget.documentId!);
        if (!mounted) return;
        setState(() {
          _id = d.id;
          _explanation = d.explanation;
          _tests = [
            for (final i in d.items.where((i) => i.group == 'test'))
              i.shown ?? '',
          ];
          _date = d.docDate;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorKey = switch (apiErrorCode(e)) {
          'not_a_report' => 'report.err.notReport',
          'unsupported_file_type' || 'file_too_large' => 'rx.err.type',
          'key_not_set' => 'voice.keyNotSet',
          _ =>
            e is DioException && e.response == null
                ? 'voice.err.network'
                : 'rx.err.read',
        };
      });
    }
  }

  Future<void> _offerSteps(List<ProposedAction> proposals) async {
    if (proposals.isEmpty || !mounted) return;
    final lang = ref.read(langProvider);
    final ok = await showConfirmSheet(
      context,
      title: tr(lang, 'report.markDone'),
      rows: [
        for (final p in proposals)
          (tr(lang, 'status.done'), p.payload['step_title'] as String),
      ],
      source: tr(lang, 'report.title'),
      yesLabel: tr(lang, 'confirm.yes'),
      noLabel: tr(lang, 'confirm.no'),
    );
    final voice = ref.read(voiceApiProvider);
    for (final p in proposals) {
      try {
        ok ? await voice.confirm(p.id) : await voice.reject(p.id);
      } catch (_) {}
    }
    ref.invalidate(journeyProvider);
    ref.invalidate(prescriptionsProvider);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'report.saved'))));
    }
  }

  Future<void> _openOriginal() async {
    if (_id == null) return;
    try {
      final url = await ref.read(rxApiProvider).viewUrl(_id!);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr(ref.read(langProvider), 'voice.err.network')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'report.title'))),
      body: SafeArea(
        child: _loading
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: AsSpace.lg),
                    Text(tr(lang, 'report.reading'), style: t.bodyLarge),
                  ],
                ),
              )
            : _errorKey != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AsSpace.page),
                  child: Text(
                    tr(lang, _errorKey!),
                    style: t.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(AsSpace.page),
                children: [
                  if (widget.bytes != null &&
                      !(widget.filename ?? '').toLowerCase().endsWith('.pdf'))
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AsRadius.md),
                      child: Image.memory(
                        widget.bytes!,
                        height: 220,
                        fit: BoxFit.cover,
                        width: double.infinity,
                      ),
                    ),
                  const SizedBox(height: AsSpace.lg),
                  if (_explanation != null)
                    PaperCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(lang, 'rx.explanation'),
                            style: t.labelSmall?.copyWith(
                              color: AsColors.inkSoft,
                            ),
                          ),
                          const SizedBox(height: AsSpace.xs),
                          Text(_explanation!, style: t.bodyLarge),
                        ],
                      ),
                    ),
                  SectionHeader(tr(lang, 'report.tests')),
                  PaperCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final name in _tests)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AsSpace.xs,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.biotech_outlined,
                                  size: 20,
                                  color: AsColors.neel,
                                ),
                                const SizedBox(width: AsSpace.sm),
                                Expanded(
                                  child: Text(name, style: t.titleSmall),
                                ),
                              ],
                            ),
                          ),
                        if (_date != null) ...[
                          const SizedBox(height: AsSpace.sm),
                          Text(
                            '${tr(lang, 'report.date')}: ${DateFormat('d MMM y', 'en_IN').format(_date!)}',
                            style: t.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AsSpace.lg),
                  Container(
                    padding: const EdgeInsets.all(AsSpace.md),
                    decoration: BoxDecoration(
                      color: AsColors.morTint,
                      borderRadius: BorderRadius.circular(AsRadius.sm),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: AsColors.mor,
                          size: 20,
                        ),
                        const SizedBox(width: AsSpace.sm),
                        Expanded(
                          child: Text(
                            tr(lang, 'report.doctorNote'),
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AsSpace.lg),
                  OutlinedButton.icon(
                    onPressed: _openOriginal,
                    icon: const Icon(Icons.open_in_new),
                    label: Text(tr(lang, 'doc.open')),
                  ),
                ],
              ),
      ),
    );
  }
}
