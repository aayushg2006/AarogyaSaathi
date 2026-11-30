import 'package:material_ui/material_ui.dart';
import '../features/reminders/reminders.dart';
import '../features/journey/journey_models.dart';
import '../features/notifications/notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config.dart';
import '../core/strings.dart';
import 'theme/colors.dart';
import 'theme/tokens.dart';

/// Five plain tabs; the mic floats above them, always one tap away. Labels are
/// always visible (no icon-only navigation) and every target is at least 56 dp.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final items = [
      (Icons.today_outlined, Icons.today, tr(lang, 'tab.today')),
      (Icons.route_outlined, Icons.route, tr(lang, 'tab.journey')),
      (Icons.alarm_outlined, Icons.alarm, tr(lang, 'tab.reminders')),
      (Icons.description_outlined, Icons.description, tr(lang, 'tab.records')),
      (Icons.place_outlined, Icons.place, tr(lang, 'tab.find')),
    ];

    Widget tab(int i) {
      final selected = shell.currentIndex == i;
      final (icon, activeIcon, label) = items[i];
      final color = selected ? AsColors.neel : AsColors.inkSoft;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          label: label,
          child: InkWell(
            onTap: () =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? activeIcon : icon, color: color),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      floatingActionButton: _MicButton(
        label: tr(lang, 'mic.hint'),
        onTap: () async {
          await context.push('/voice');
          // Steps and reminders saved by voice show up straight away.
          ref.invalidate(journeyProvider);
          ref.invalidate(remindersProvider);
          ref.invalidate(notificationsProvider);
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: AppConfig.hasSupabase
          ? shell
          : Column(
              children: [
                _DemoBanner(text: tr(lang, 'demo.mode')),
                Expanded(child: shell),
              ],
            ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AsColors.card,
          border: Border(top: BorderSide(color: AsColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: AsSize.bottomBar,
            child: Row(
              children: [for (var i = 0; i < items.length; i++) tab(i)],
            ),
          ),
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AsSpace.sm),
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: AsColors.haldi,
          shape: const CircleBorder(
            side: BorderSide(color: AsColors.haldiTint, width: 4),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox(
              width: 68,
              height: 68,
              child: Icon(
                Icons.mic_none_rounded,
                color: AsColors.ink,
                size: 30,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the build has no Supabase config (keyless `docker compose up`).
class _DemoBanner extends StatelessWidget {
  const _DemoBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AsColors.haldiTint,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AsSpace.page,
            vertical: AsSpace.sm,
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, size: 20, color: AsColors.ink),
              const SizedBox(width: AsSpace.sm),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
