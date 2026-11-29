import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/session_provider.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';

/// First launch: big tiles, each language written in its own script.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AsSpace.page),
          children: [
            const SizedBox(height: AsSpace.xl),
            Text(
              'आरोग्य साथी',
              style: t.displaySmall?.copyWith(color: AsColors.neel),
            ),
            const SizedBox(height: AsSpace.sm),
            const ToranDivider(),
            const SizedBox(height: AsSpace.xl),
            Text(tr(lang, 'onb.lang.title'), style: t.headlineSmall),
            const SizedBox(height: AsSpace.xs),
            Text(
              tr(lang, 'onb.lang.sub'),
              style: t.bodyMedium?.copyWith(color: AsColors.inkSoft),
            ),
            const SizedBox(height: AsSpace.xl),
            for (final l in AppLang.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AsSpace.md),
                child: PaperCard(
                  accent: l == lang ? AsColors.neel : null,
                  onTap: () {
                    ref.read(langProvider.notifier).set(l);
                    ref.read(sessionGateProvider).languageChosen();
                  },
                  child: Semantics(
                    button: true,
                    label: l.nativeName,
                    child: SizedBox(
                      height: AsSize.minTap,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(l.nativeName, style: t.headlineSmall),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: AsColors.inkSoft,
                          ),
                        ],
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
