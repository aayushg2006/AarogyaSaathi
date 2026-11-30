import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/theme.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';

/// First screen (layout from the Stitch reference, our colours): what the app does,
/// a plain "not medical advice" note, one primary action, and a language link.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AsSpace.page,
            AsSpace.lg,
            AsSpace.page,
            AsSpace.xl,
          ),
          children: [
            Text('आरोग्य साथी', style: wordmarkStyle(size: 22)),
            const SizedBox(height: AsSpace.lg),
            // Hero: prescription -> voice -> place, joined by a dotted path.
            Container(
              height: 140,
              decoration: BoxDecoration(
                color: AsColors.neelTint,
                borderRadius: BorderRadius.circular(AsRadius.md),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _HeroIcon(Icons.description_outlined),
                  _Dots(),
                  _HeroIcon(Icons.mic_none_rounded, accent: true),
                  _Dots(),
                  _HeroIcon(Icons.place_outlined),
                ],
              ),
            ),
            const SizedBox(height: AsSpace.xl),
            Text(tr(lang, 'welcome.title'), style: t.headlineMedium),
            const SizedBox(height: AsSpace.lg),
            for (final (icon, key) in [
              (Icons.document_scanner_outlined, 'welcome.f1'),
              (Icons.mic_none_rounded, 'welcome.f2'),
              (Icons.map_outlined, 'welcome.f3'),
            ]) ...[
              PaperCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AsSpace.lg,
                  vertical: AsSpace.md,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AsColors.neelTint,
                      child: Icon(icon, color: AsColors.neel, size: 22),
                    ),
                    const SizedBox(width: AsSpace.md),
                    Expanded(child: Text(tr(lang, key), style: t.bodyLarge)),
                  ],
                ),
              ),
              const SizedBox(height: AsSpace.sm),
            ],
            const SizedBox(height: AsSpace.sm),
            Container(
              padding: const EdgeInsets.all(AsSpace.md),
              decoration: BoxDecoration(
                color: AsColors.morTint,
                borderRadius: BorderRadius.circular(AsRadius.sm),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: AsColors.mor, size: 20),
                  const SizedBox(width: AsSpace.sm),
                  Expanded(
                    child: Text(tr(lang, 'welcome.note'), style: t.bodyMedium),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AsSpace.xl),
            FilledButton.icon(
              onPressed: () => context.go('/onboarding/language'),
              icon: const Icon(Icons.arrow_forward),
              label: Text(tr(lang, 'welcome.start')),
            ),
            const SizedBox(height: AsSpace.sm),
            Center(
              child: TextButton.icon(
                onPressed: () => context.go('/onboarding/language'),
                icon: const Icon(Icons.translate, size: 18),
                label: Text(
                  '${tr(lang, 'welcome.language')}: ${lang.nativeName}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroIcon extends StatelessWidget {
  const _HeroIcon(this.icon, {this.accent = false});

  final IconData icon;
  final bool accent;

  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      color: accent ? AsColors.haldi : AsColors.card,
      borderRadius: BorderRadius.circular(AsRadius.md),
      border: Border.all(color: AsColors.line),
    ),
    child: Icon(icon, color: accent ? AsColors.ink : AsColors.neel, size: 28),
  );
}

class _Dots extends StatelessWidget {
  const _Dots();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 36,
    child: Text(
      '· · ·',
      textAlign: TextAlign.center,
      style: TextStyle(color: AsColors.inkSoft, fontSize: 18),
    ),
  );
}
