import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import '../../core/strings.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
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
              if (v != null) ref.read(langProvider.notifier).set(v);
            },
            child: Column(
              children: [
                for (final l in AppLang.values)
                  RadioListTile<AppLang>(value: l, title: Text(l.nativeName)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
