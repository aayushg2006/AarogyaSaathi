import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

/// One proposal from the assistant that is NOT saved until the patient confirms.
class ProposedAction {
  ProposedAction({required this.id, required this.type, required this.payload});

  factory ProposedAction.fromJson(Map<String, dynamic> j) => ProposedAction(
    id: j['id'] as String,
    type: j['action_type'] as String,
    payload: Map<String, dynamic>.from(j['payload'] as Map),
  );

  final String id;
  final String type;
  final Map<String, dynamic> payload;
}

/// kind: answer | emergency | treatment_redirect | confirmed | rejected
class ChatReply {
  ChatReply({
    required this.text,
    required this.language,
    required this.kind,
    required this.actions,
  });

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
    text: j['reply'] as String,
    language: j['language'] as String,
    kind: j['kind'] as String? ?? 'answer',
    actions: [
      for (final a in (j['actions'] as List? ?? const []))
        ProposedAction.fromJson(Map<String, dynamic>.from(a as Map)),
    ],
  );

  final String text;
  final String language;
  final String kind;
  final List<ProposedAction> actions;
}

class Transcript {
  Transcript(this.text, this.language);
  final String text;
  final String language;
}

String newConversationId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final r = Random.secure();
  return 'c${List.generate(16, (_) => chars[r.nextInt(chars.length)]).join()}';
}

class VoiceApi {
  VoiceApi(this._dio);
  final Dio _dio;

  Future<Transcript> transcribe(
    Uint8List wav, {
    required String language,
    String? conversationId,
  }) async {
    final form = FormData.fromMap({
      'audio': MultipartFile.fromBytes(
        wav,
        filename: 'turn.wav',
        contentType: DioMediaType('audio', 'wav'),
      ),
      'language': language,
      'conversation_id': ?conversationId,
    });
    final r = await _dio.post<Map<String, dynamic>>(
      '/api/v1/voice/transcribe',
      data: form,
    );
    return Transcript(r.data!['text'] as String, r.data!['language'] as String);
  }

  Future<ChatReply> chat(
    String message, {
    required String conversationId,
    String? language, // spoken language; null = server decides from the text
    double? lat,
    double? lng,
  }) async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/api/v1/chat',
      data: {
        'message': message,
        'conversation_id': conversationId,
        'language': ?language,
        'lat': ?lat,
        'lng': ?lng,
      },
    );
    return ChatReply.fromJson(r.data!);
  }

  Future<void> confirm(String actionId) =>
      _dio.post<void>('/api/v1/actions/$actionId/confirm');

  Future<void> reject(String actionId) =>
      _dio.post<void>('/api/v1/actions/$actionId/reject');

  /// WAV bytes of the spoken reply (Sarvam Bulbul).
  Future<Uint8List> speak(
    String text,
    String language, {
    String speaker = 'female',
    double pace = 0.95,
  }) async {
    final r = await _dio.post<List<int>>(
      '/api/v1/voice/speak',
      data: {
        'text': text,
        'language': language,
        'speaker': speaker,
        'pace': pace,
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(r.data ?? const []);
  }
}

final voiceApiProvider = Provider<VoiceApi>(
  (ref) => VoiceApi(ref.watch(apiClientProvider)),
);
