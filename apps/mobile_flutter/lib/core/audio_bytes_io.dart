import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Where `record` should write the next clip.
Future<String> newRecordingPath() async {
  final dir = await getTemporaryDirectory();
  return '${dir.path}/turn_${DateTime.now().millisecondsSinceEpoch}.wav';
}

/// Reads and deletes the clip (voice is never kept on the device).
Future<Uint8List> readRecording(String path) async {
  final file = File(path);
  final bytes = await file.readAsBytes();
  try {
    await file.delete();
  } catch (_) {}
  return bytes;
}
