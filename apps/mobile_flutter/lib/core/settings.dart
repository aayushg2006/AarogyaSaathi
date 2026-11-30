import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Per-device preferences (Settings screen). Stored on the phone only.
class AppSettings {
  const AppSettings({
    this.textScale = 1.0,
    this.spokenReplies = true,
    this.speaker = 'female',
    this.pace = 0.95,
    this.handsFree = true,
    this.pauseSeconds = 5,
    this.reminderHour = 9,
    this.useGps = true,
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    textScale: (j['textScale'] as num?)?.toDouble() ?? 1.0,
    spokenReplies: j['spokenReplies'] as bool? ?? true,
    speaker: j['speaker'] as String? ?? 'female',
    pace: (j['pace'] as num?)?.toDouble() ?? 0.95,
    handsFree: j['handsFree'] as bool? ?? true,
    pauseSeconds: (j['pauseSeconds'] as num?)?.toInt() ?? 5,
    reminderHour: (j['reminderHour'] as num?)?.toInt() ?? 9,
    useGps: j['useGps'] as bool? ?? true,
  );

  final double textScale; // 1.0 - 1.4
  final bool spokenReplies;
  final String speaker; // female | male
  final double pace; // 0.8 - 1.2
  final bool handsFree;
  final int pauseSeconds; // 3 | 5 | 7
  final int reminderHour; // 0-23
  final bool useGps;

  Map<String, dynamic> toJson() => {
    'textScale': textScale,
    'spokenReplies': spokenReplies,
    'speaker': speaker,
    'pace': pace,
    'handsFree': handsFree,
    'pauseSeconds': pauseSeconds,
    'reminderHour': reminderHour,
    'useGps': useGps,
  };

  AppSettings copyWith({
    double? textScale,
    bool? spokenReplies,
    String? speaker,
    double? pace,
    bool? handsFree,
    int? pauseSeconds,
    int? reminderHour,
    bool? useGps,
  }) => AppSettings(
    textScale: textScale ?? this.textScale,
    spokenReplies: spokenReplies ?? this.spokenReplies,
    speaker: speaker ?? this.speaker,
    pace: pace ?? this.pace,
    handsFree: handsFree ?? this.handsFree,
    pauseSeconds: pauseSeconds ?? this.pauseSeconds,
    reminderHour: reminderHour ?? this.reminderHour,
    useGps: useGps ?? this.useGps,
  );
}

const _storage = FlutterSecureStorage();
const _key = 'app_settings';

Future<AppSettings> loadSettings() async {
  try {
    final raw = await _storage.read(key: _key);
    if (raw != null) {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    }
  } catch (_) {}
  return const AppSettings();
}

class SettingsNotifier extends Notifier<AppSettings> {
  /// Set in main() from storage before the first frame.
  static AppSettings initial = const AppSettings();

  @override
  AppSettings build() => initial;

  Future<void> update(AppSettings Function(AppSettings) change) async {
    state = change(state);
    try {
      await _storage.write(key: _key, value: jsonEncode(state.toJson()));
    } catch (_) {}
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
