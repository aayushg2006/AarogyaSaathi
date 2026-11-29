import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/widgets.dart';

class JourneyStep {
  const JourneyStep({
    required this.title,
    required this.kind,
    required this.status,
    required this.sourceKey,
    this.due,
    this.isDemo = false,
  });

  final String title; // medical term kept in English, e.g. "Thyroid Profile"
  final String kind; // test | follow_up | referral | other
  final StepStatus status;
  final String sourceKey; // string-table key, e.g. 'source.prescription'
  final DateTime? due;
  final bool isDemo;
}

/// DEMO data so the UI can be built before the API exists.
/// TODO(T-M6): replace with GET /api/v1/journeys and /api/v1/journeys/next.
final journeyStepsProvider = Provider<List<JourneyStep>>((ref) {
  final now = DateTime.now();
  return [
    JourneyStep(
      title: 'CBC',
      kind: 'test',
      status: StepStatus.done,
      sourceKey: 'source.prescription',
      due: now.subtract(const Duration(days: 1)),
      isDemo: true,
    ),
    JourneyStep(
      title: 'Thyroid Profile',
      kind: 'test',
      status: StepStatus.pending,
      sourceKey: 'source.prescription',
      due: now.add(const Duration(days: 1)),
      isDemo: true,
    ),
    JourneyStep(
      title: 'Follow-up consultation',
      kind: 'follow_up',
      status: StepStatus.pending,
      sourceKey: 'source.prescription',
      due: now.add(const Duration(days: 6)),
      isDemo: true,
    ),
  ];
});
