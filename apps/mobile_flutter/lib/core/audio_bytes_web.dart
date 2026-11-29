import 'dart:typed_data';

import 'package:dio/dio.dart';

/// The web recorder ignores the path and returns a blob: URL from stop().
Future<String> newRecordingPath() async => '';

Future<Uint8List> readRecording(String blobUrl) async {
  final resp = await Dio().get<List<int>>(
    blobUrl,
    options: Options(responseType: ResponseType.bytes),
  );
  return Uint8List.fromList(resp.data ?? const []);
}
