import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/tokens.dart';
import '../../core/config.dart';
import '../../core/strings.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _setLang(WidgetRef ref, AppLang lang) async {
    ref.read(langProvider.notifier).set(lang);
    if (!AppConfig.hasSupabase) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      await client
          .from('profiles')
          .update({'preferred_language': lang.code})
          .eq('id', user.id);
    } catch (_) {
      // Device keeps the choice; the account copy syncs next time.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final signedIn =
        AppConfig.hasSupabase &&
        Supabase.instance.client.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AsSpace.page),
        children: [
          Text(
            'Language / भाषा',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AsSpace.sm),
          RadioGroup<AppLang>(
            groupValue: lang,
            onChanged: (v) {
              if (v != null) _setLang(ref, v);
            },
            child: Column(
              children: [
                for (final l in AppLang.values)
                  RadioListTile<AppLang>(value: l, title: Text(l.nativeName)),
              ],
            ),
          ),
          if (signedIn) ...[
            const SizedBox(height: AsSpace.xl),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: Text(tr(lang, 'profile.signOut')),
              // The session gate hears the sign-out and the router returns to onboarding.
              onPressed: () => Supabase.instance.client.auth.signOut(),
            ),
          ],
        ],
      ),
    );
  }
}
