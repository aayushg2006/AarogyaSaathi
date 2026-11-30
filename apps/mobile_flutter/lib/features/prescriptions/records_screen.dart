import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import 'rx_api.dart';
import 'report_screen.dart';
import 'rx_review_screen.dart';

const _maxBytes = 5 * 1024 * 1024;

/// "Parche" — prescriptions, newest first. Add by camera, gallery or PDF.
class RecordsScreen extends ConsumerWidget {
  const RecordsScreen({super.key});

  Future<void> _add(
    BuildContext context,
    WidgetRef ref, {
    bool report = false,
  }) async {
    final lang = ref.read(langProvider);
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AsColors.card,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (key, icon) in [
              ('camera', Icons.photo_camera_outlined),
              ('gallery', Icons.photo_library_outlined),
              ('pdf', Icons.picture_as_pdf_outlined),
            ])
              ListTile(
                minTileHeight: AsSize.minTap,
                leading: Icon(icon, color: AsColors.neel),
                title: Text(tr(lang, 'rx.$key')),
                onTap: () => Navigator.pop(context, key),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;

    Uint8List? bytes;
    String filename = 'prescription.jpg';
    if (choice == 'pdf') {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (files.isEmpty) return;
      bytes = await files.first.xFile.readAsBytes();
      filename = files.first.name;
    } else {
      // ~1600 px and JPEG 80 keeps handwriting readable and the upload well under 1 MB.
      final photo = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (photo == null) return;
      bytes = await photo.readAsBytes();
    }
    if (!context.mounted) return;
    if (bytes.length > _maxBytes) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'rx.err.type'))));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => report
            ? ReportScreen.upload(bytes: bytes!, filename: filename)
            : RxReviewScreen.upload(bytes: bytes!, filename: filename),
      ),
    );
    ref.invalidate(prescriptionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final list = ref.watch(prescriptionsProvider);
    final filter = ref.watch(_filterProvider);
    final addButton = FilledButton.icon(
      onPressed: AppConfig.hasSupabase ? () => _add(context, ref) : null,
      icon: const Icon(Icons.add_a_photo_outlined),
      label: Text(tr(lang, 'rx.add')),
    );

    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'tab.records'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(prescriptionsProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AsSpace.page,
            AsSpace.lg,
            AsSpace.page,
            120,
          ),
          children: [
            addButton,
            const SizedBox(height: AsSpace.sm),
            OutlinedButton.icon(
              onPressed: AppConfig.hasSupabase
                  ? () => _add(context, ref, report: true)
                  : null,
              icon: const Icon(Icons.biotech_outlined),
              label: Text(tr(lang, 'report.add')),
            ),
            const SizedBox(height: AsSpace.md),
            Wrap(
              spacing: AsSpace.sm,
              children: [
                for (final (key, label) in [
                  ('all', 'records.all'),
                  ('prescription', 'records.rx'),
                  ('report', 'records.reports'),
                ])
                  ChoiceChip(
                    label: Text(tr(lang, label)),
                    selected: filter == key,
                    onSelected: (_) =>
                        ref.read(_filterProvider.notifier).set(key),
                  ),
              ],
            ),
            const SizedBox(height: AsSpace.md),
            ...switch (list) {
              AsyncData(:final value) when value.isEmpty => [
                const SizedBox(height: AsSpace.xxl),
                const Icon(
                  Icons.description_outlined,
                  size: 56,
                  color: AsColors.inkFaint,
                ),
                const SizedBox(height: AsSpace.lg),
                Text(
                  tr(lang, 'records.empty'),
                  style: t.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
              AsyncData(:final value) => [
                for (final rx in value.where(
                  (d) => filter == 'all' || d.docType == filter,
                )) ...[
                  _RxCard(rx: rx, lang: lang),
                  const SizedBox(height: AsSpace.md),
                ],
              ],
              AsyncError() => [
                Text(
                  tr(lang, 'voice.err.network'),
                  style: t.bodyMedium?.copyWith(color: AsColors.mitti),
                ),
              ],
              _ => [const Center(child: CircularProgressIndicator())],
            },
          ],
        ),
      ),
    );
  }
}

class _RxCard extends StatelessWidget {
  const _RxCard({required this.rx, required this.lang});

  final Prescription rx;
  final AppLang lang;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final unclear = (rx.counts['unclear'] as num?)?.toInt() ?? 0;
    final date = DateFormat('d MMM y, h:mm a', 'en_IN').format(rx.createdAt);
    return PaperCard(
      accent: switch (rx.status) {
        'needs_review' => AsColors.haldi,
        'partially_confirmed' || 'failed' => AsColors.mitti,
        _ => AsColors.neem,
      },
      onTap: rx.status == 'failed'
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => rx.docType == 'report'
                    ? ReportScreen.existing(documentId: rx.id)
                    : RxReviewScreen.existing(prescriptionId: rx.id),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                rx.docType == 'report'
                    ? Icons.biotech_outlined
                    : Icons.description_outlined,
                size: 20,
                color: AsColors.neel,
              ),
              const SizedBox(width: AsSpace.sm),
              Expanded(child: Text(date, style: t.titleMedium)),
              Text(tr(lang, 'rx.status.${rx.status}'), style: t.labelMedium),
            ],
          ),
          const SizedBox(height: AsSpace.xs),
          Text(
            '${tr(lang, 'rx.counts')}: ${rx.counts['medicines'] ?? 0} · ${rx.counts['tests'] ?? 0}',
            style: t.bodySmall,
          ),
          if (unclear > 0)
            Text(
              '${tr(lang, 'status.unclear')}: $unclear',
              style: t.bodySmall?.copyWith(color: AsColors.mitti),
            ),
          if (rx.explanation != null) ...[
            const SizedBox(height: AsSpace.sm),
            Text(
              rx.explanation!,
              style: t.bodyMedium,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterNotifier extends Notifier<String> {
  @override
  String build() => 'all';

  void set(String v) => state = v;
}

final _filterProvider = NotifierProvider.autoDispose<_FilterNotifier, String>(
  _FilterNotifier.new,
);
