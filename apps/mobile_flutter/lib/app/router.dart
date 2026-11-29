import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/facilities/find_screen.dart';
import '../features/home/today_screen.dart';
import '../features/journey/journey_screen.dart';
import '../features/prescriptions/records_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/voice/voice_screen.dart';
import 'shell.dart';

// TODO(T-M4): add /onboarding (language -> phone OTP -> name) and redirect when signed out.
final appRouter = GoRouter(
  initialLocation: '/today',
  routes: [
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
            GoRoute(path: '/records', builder: (_, _) => const RecordsScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/find', builder: (_, _) => const FindScreen()),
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
  ],
);
