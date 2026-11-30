import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../core/session.dart';
import '../features/caregiver/family_screen.dart';
import '../features/notifications/notifications.dart';
import '../features/reminders/reminders_screen.dart';
import '../features/facilities/find_screen.dart';
import '../features/home/today_screen.dart';
import '../features/journey/journey_screen.dart';
import '../features/onboarding/language_screen.dart';
import '../features/onboarding/phone_screen.dart';
import '../features/onboarding/profile_setup_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/prescriptions/records_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/voice/voice_screen.dart';
import 'shell.dart';

/// Where each gate state must land. null = anywhere outside onboarding.
String? _requiredPath(GateState s) => switch (s) {
  GateState.loading => '/loading',
  GateState.needsLanguage => '/onboarding/welcome',
  GateState.signedOut => '/onboarding/phone',
  GateState.needsProfile => '/onboarding/profile',
  GateState.demo || GateState.ready => null,
};

GoRouter buildRouter(SessionGate gate) => GoRouter(
  initialLocation: '/today',
  refreshListenable: gate,
  redirect: (context, state) {
    final here = state.matchedLocation;
    final required = _requiredPath(gate.state);
    if (required != null) {
      // The welcome screen leads to the language choice; both are allowed before it is saved.
      if (required == '/onboarding/welcome' && here == '/onboarding/language') {
        return null;
      }
      return here == required ? null : required;
    }
    // Signed in (or demo): keep people out of onboarding and the loading page.
    if (here.startsWith('/onboarding') || here == '/loading') return '/today';
    return null;
  },
  routes: [
    GoRoute(path: '/loading', builder: (_, _) => const _LoadingScreen()),
    GoRoute(
      path: '/onboarding/welcome',
      builder: (_, _) => const WelcomeScreen(),
    ),
    GoRoute(
      path: '/onboarding/language',
      builder: (_, _) => const LanguageScreen(),
    ),
    GoRoute(path: '/onboarding/phone', builder: (_, _) => const PhoneScreen()),
    GoRoute(
      path: '/onboarding/profile',
      builder: (_, _) => const ProfileSetupScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/today', builder: (_, _) => const TodayScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/journey', builder: (_, _) => const JourneyScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/reminders',
              builder: (_, _) => const RemindersScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/records', builder: (_, _) => const RecordsScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/find',
              builder: (_, state) => FindScreen(
                key: ValueKey(state.uri.query),
                initialKind: state.uri.queryParameters['kind'],
                forTest: state.uri.queryParameters['test'],
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/voice',
      pageBuilder: (_, _) =>
          const MaterialPage(fullscreenDialog: true, child: VoiceScreen()),
    ),
    GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
    GoRoute(path: '/family', builder: (_, _) => const FamilyScreen()),
    GoRoute(
      path: '/notifications',
      builder: (_, _) => const NotificationsScreen(),
    ),
  ],
);

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
