import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import '../../core/strings.dart';

/// "Khojein" — curated facilities near the patient, filtered by what is pending.
/// TODO(T-M7): GET /api/v1/facilities with geolocator; cards with call + directions.
class FindScreen extends ConsumerStatefulWidget {
  const FindScreen({super.key});

  @override
  ConsumerState<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends ConsumerState<FindScreen> {
  static const _types = {
    'diagnostic_lab': ('Lab', Icons.biotech_outlined),
    'hospital': ('Hospital', Icons.local_hospital_outlined),
    'clinic': ('Clinic', Icons.medical_services_outlined),
    'pharmacy': ('Pharmacy', Icons.medication_outlined),
  };
  String _selected = 'diagnostic_lab';

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'find.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AsSpace.page,
          AsSpace.sm,
          AsSpace.page,
          120,
        ),
        children: [
          Wrap(
            spacing: AsSpace.sm,
            runSpacing: AsSpace.sm,
            children: [
              for (final e in _types.entries)
                ChoiceChip(
                  avatar: Icon(e.value.$2, size: 18),
                  label: Text(e.value.$1),
                  selected: _selected == e.key,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _selected = e.key),
                ),
            ],
          ),
          const SizedBox(height: AsSpace.xl),
          Text(
            'Results from the curated dataset will appear here, with approximate distance, '
            'listed services, last-verified date, and Call / Directions buttons.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
