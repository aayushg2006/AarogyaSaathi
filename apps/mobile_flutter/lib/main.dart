import 'package:material_ui/material_ui.dart';
import 'core/notifications.dart';
import 'core/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/router.dart';
import 'app/theme/colors.dart';
import 'app/theme/theme.dart';
import 'core/config.dart';
import 'core/session.dart';
import 'core/session_provider.dart';
import 'core/strings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  if (AppConfig.hasSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseKey,
    );
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AsColors.paper,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AsColors.card,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  SettingsNotifier.initial = await loadSettings();
  final savedLang = await loadSavedLang();
  if (savedLang != null) LangNotifier.initial = savedLang;
  final gate = SessionGate(languageChosen: savedLang != null);
  final router = buildRouter(gate);
  await Notifications.init();
  // Tapping a reminder opens the voice screen ("ho gaya?").
  Notifications.onTap = () => router.push('/voice');
  runApp(
    ProviderScope(
      overrides: [sessionGateProvider.overrideWithValue(gate)],
      child: AarogyaSaathiApp(router: router),
    ),
  );
}

class AarogyaSaathiApp extends ConsumerWidget {
  const AarogyaSaathiApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textScale = ref.watch(settingsProvider).textScale;
    return MaterialApp.router(
      title: 'Aarogya-Saathi',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: router,
      // Older users often raise system font size; honour it but keep layouts intact.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        // Settings text size is the floor; system size can go up to 1.4x.
        final scale = mq.textScaler.clamp(
          minScaleFactor: textScale,
          maxScaleFactor: textScale > 1.4 ? textScale : 1.4,
        );
        return MediaQuery(
          data: mq.copyWith(textScaler: scale),
          child: child!,
        );
      },
    );
  }
}
