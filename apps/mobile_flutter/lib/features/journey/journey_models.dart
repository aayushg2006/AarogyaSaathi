import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/widgets/widgets.dart';

/// One step of the patient's confirmed journey (from /api/v1/journeys/current).
class JourneyStep {
  const JourneyStep({
    required this.title,
    required this.kind,
    required this.rawStatus,
    required this.sourceType,
    this.id,
    this.due,
    this.description,
    this.isDemo = false,
  });

  factory JourneyStep.fromJson(Map<String, dynamic> j) => JourneyStep(
    id: j['id'] as String,
    title: j['title'] as String,
    kind: j['step_type'] as String? ?? 'other',
    rawStatus: j['status'] as String,
    sourceType: j['source_type'] as String? ?? 'manual',
    due: j['due_at'] == null
        ? null
        : DateTime.parse(j['due_at'] as String).toLocal(),
    description: j['description'] as String?,
  );

  final String? id;
  final String title; // medical term kept in English, e.g. "Thyroid Profile"
  final String kind; // test | follow_up | referral | other
  final String
  rawStatus; // planned | upcoming | postponed | completed | not_applicable | ...
  final String sourceType; // prescription_review | voice | manual | referral
  final DateTime? due;
  final String?
  description; // e.g. the follow-up instruction exactly as written
  final bool isDemo;

  bool get isOpen => const {
    'planned',
    'upcoming',
    'postponed',
    'needs_confirmation',
  }.contains(rawStatus);

  StepStatus get status => switch (rawStatus) {
    'completed' => StepStatus.done,
    'not_applicable' || 'cancelled' => StepStatus.skipped,
    _ => StepStatus.pending,
  };

  String get statusKey => switch (rawStatus) {
    'completed' => 'status.done',
    'postponed' => 'status.postponed',
    'not_applicable' || 'cancelled' => 'status.notApplicable',
    _ => 'status.pending',
  };

  /// Where this step came from, shown on every card (design rule: sources visible).
  String get sourceKey => sourceType == 'prescription_review'
      ? 'source.prescription'
      : 'source.you';
}

/// Sample steps for demo mode (no keys). Always carry the DEMO badge.
List<JourneyStep> _demoSteps() {
  final now = DateTime.now();
  return [
    JourneyStep(
      title: 'Thyroid Profile',
      kind: 'test',
      rawStatus: 'planned',
      sourceType: 'prescription_review',
      due: now.add(const Duration(days: 1)),
      isDemo: true,
    ),
    JourneyStep(
      title: 'Follow-up consultation',
      kind: 'follow_up',
      rawStatus: 'planned',
      sourceType: 'prescription_review',
      due: now.add(const Duration(days: 6)),
      isDemo: true,
    ),
    JourneyStep(
      title: 'CBC',
      kind: 'test',
      rawStatus: 'completed',
      sourceType: 'prescription_review',
      due: now.subtract(const Duration(days: 1)),
      isDemo: true,
    ),
  ];
}

/// Open steps first (earliest due), then finished ones. Refresh with ref.invalidate.
final journeyProvider = FutureProvider.autoDispose<List<JourneyStep>>((
  ref,
) async {
  if (!AppConfig.hasSupabase) return _demoSteps();
  final r = await ref
      .watch(apiClientProvider)
      .get<Map<String, dynamic>>('/api/v1/journeys/current');
  return [
    for (final s in (r.data!['steps'] as List))
      JourneyStep.fromJson(Map<String, dynamic>.from(s as Map)),
  ];
});

/// First name for the greeting ("Namaste, Sunita ji").
final firstNameProvider = FutureProvider.autoDispose<String?>((ref) async {
  if (!AppConfig.hasSupabase) return 'Sunita';
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) return null;
  final row = await client
      .from('profiles')
      .select('display_name')
      .eq('id', user.id)
      .maybeSingle();
  final name = (row?['display_name'] as String?)?.trim();
  return name == null || name.isEmpty ? null : name.split(' ').first;
});

class JourneyApi {
  JourneyApi(this._ref);
  final Ref _ref;

  /// Patient-driven change after a confirm sheet. dueDate only when postponing.
  Future<void> updateStep(String id, String status, {DateTime? dueDate}) async {
    await _ref
        .read(apiClientProvider)
        .patch<void>(
          '/api/v1/journeys/steps/$id',
          data: {
            'status': status,
            if (dueDate != null)
              'due_date':
                  '${dueDate.year.toString().padLeft(4, '0')}-${dueDate.month.toString().padLeft(2, '0')}-${dueDate.day.toString().padLeft(2, '0')}',
          },
        );
  }
}

final journeyApiProvider = Provider<JourneyApi>(JourneyApi.new);
