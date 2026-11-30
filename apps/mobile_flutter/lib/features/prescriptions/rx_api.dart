import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../voice/voice_api.dart';

/// One value read from the prescription. `status` is decided by the server:
/// readable | needs_confirmation | unclear | not_present | user_edited.
class RxItem {
  RxItem.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      group = j['item_group'] as String,
      index = (j['item_index'] as num).toInt(),
      key = j['field_key'] as String,
      extracted = j['extracted_text'] as String?,
      confirmedText = j['user_confirmed_text'] as String?,
      status = j['field_status'] as String,
      reviewed = j['reviewed_at'] != null;

  final String id;
  final String group;
  final int index;
  final String key;
  final String? extracted;
  final String? confirmedText;
  final String status;
  final bool reviewed;

  bool get isUnclear => status == 'unclear';
  bool get isAbsent => status == 'not_present';
  bool get needsCheck => status == 'needs_confirmation' && !reviewed;

  /// What to show: the patient's own correction wins over the extracted text.
  String? get shown => confirmedText ?? extracted;
}

class Prescription {
  Prescription.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      createdAt = DateTime.parse(j['created_at'] as String).toLocal(),
      status = j['status'] as String,
      docType = j['doc_type'] as String? ?? 'prescription',
      docDate = j['doc_date'] == null
          ? null
          : DateTime.tryParse(j['doc_date'] as String),
      linkedStepId = j['journey_step_id'] as String?,
      explanation = j['explanation'] as String?,
      explanationLanguage = j['explanation_language'] as String?,
      items = [
        for (final i in (j['items'] as List? ?? const []))
          RxItem.fromJson(Map<String, dynamic>.from(i as Map)),
      ],
      counts = Map<String, dynamic>.from(j['counts'] as Map? ?? const {}),
      proposals = [
        for (final p in (j['proposals'] as List? ?? const []))
          ProposedAction.fromJson(Map<String, dynamic>.from(p as Map)),
      ];

  final String id;
  final DateTime createdAt;
  final String status;
  final String docType; // prescription | report | other
  final DateTime? docDate;
  final String? linkedStepId;
  final String? explanation;
  final String? explanationLanguage;
  final List<RxItem> items;
  final Map<String, dynamic> counts;
  final List<ProposedAction> proposals;
}

class RxApi {
  RxApi(this._dio);
  final Dio _dio;

  /// Uploads and reads in one call (~5-15 s).
  Future<Prescription> upload(
    Uint8List bytes,
    String filename, {
    required String language,
  }) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'language': language,
    });
    final r = await _dio.post<Map<String, dynamic>>(
      '/api/v1/prescriptions',
      data: form,
      options: Options(receiveTimeout: const Duration(seconds: 90)),
    );
    return Prescription.fromJson(r.data!);
  }

  Future<List<Prescription>> list() async {
    final r = await _dio.get<Map<String, dynamic>>('/api/v1/prescriptions');
    return [
      for (final p in (r.data!['prescriptions'] as List))
        Prescription.fromJson(Map<String, dynamic>.from(p as Map)),
    ];
  }

  /// Lab report: organised, never interpreted. Returns proposals for matching steps.
  Future<ReportResult> uploadReport(
    Uint8List bytes,
    String filename, {
    required String language,
  }) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'language': language,
    });
    final r = await _dio.post<Map<String, dynamic>>(
      '/api/v1/documents',
      data: form,
      options: Options(receiveTimeout: const Duration(seconds: 90)),
    );
    return ReportResult.fromJson(r.data!);
  }

  /// Short-lived signed link to the original file.
  Future<String> viewUrl(String id) async {
    final r = await _dio.get<Map<String, dynamic>>('/api/v1/documents/$id/url');
    return r.data!['url'] as String;
  }

  Future<Prescription> get(String id) async {
    final r = await _dio.get<Map<String, dynamic>>('/api/v1/prescriptions/$id');
    return Prescription.fromJson(r.data!);
  }

  /// changes: (itemId, 'confirm'|'edit'|'unclear', text)
  Future<Prescription> review(
    String id,
    List<(String, String, String?)> changes, {
    bool finalize = false,
  }) async {
    final r = await _dio.patch<Map<String, dynamic>>(
      '/api/v1/prescriptions/$id/review',
      data: {
        'items': [
          for (final (itemId, action, text) in changes)
            {'item_id': itemId, 'action': action, 'text': ?text},
        ],
        'finalize': finalize,
      },
    );
    return Prescription.fromJson(r.data!);
  }
}

final rxApiProvider = Provider<RxApi>(
  (ref) => RxApi(ref.watch(apiClientProvider)),
);

final prescriptionsProvider = FutureProvider.autoDispose<List<Prescription>>((
  ref,
) async {
  if (!AppConfig.hasSupabase) return const [];
  return ref.watch(rxApiProvider).list();
});

class ReportResult {
  ReportResult.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      explanation = j['explanation'] as String?,
      tests = [for (final t in (j['tests'] as List? ?? const [])) t as String],
      docDate = j['doc_date'] == null
          ? null
          : DateTime.tryParse(j['doc_date'] as String),
      proposals = [
        for (final p in (j['proposals'] as List? ?? const []))
          ProposedAction.fromJson(Map<String, dynamic>.from(p as Map)),
      ];

  final String id;
  final String? explanation;
  final List<String> tests;
  final DateTime? docDate;
  final List<ProposedAction> proposals;
}
