import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';

/// "Parche" — prescriptions and reports.
/// TODO(T-M5): capture -> compress -> upload -> analyze -> side-by-side review screen.
class RecordsScreen extends ConsumerWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'tab.records'))),
      body: Padding(
        padding: const EdgeInsets.all(AsSpace.page),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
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
            const SizedBox(height: AsSpace.xl),
            FilledButton.icon(
              onPressed: () {}, // TODO(T-M5)
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(tr(lang, 'scan.cta')),
            ),
          ],
        ),
      ),
    );
  }
}
