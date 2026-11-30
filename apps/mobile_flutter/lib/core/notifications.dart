import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local reminder notifications (Android). Web shows reminders in the app list only.
class Notifications {
  Notifications._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// Called when a notification is tapped (opens the voice screen).
  static void Function()? onTap;

  static Future<void> init() async {
    if (kIsWeb || _ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (_) => onTap?.call(),
    );
    _ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Asks once (Android 13+). Returns false if the patient refused.
  static Future<bool> ensurePermission() async {
    if (kIsWeb) return false;
    await init();
    final granted = await _android?.requestNotificationsPermission();
    return granted ?? true; // older Android: granted at install
  }

  /// Replaces all scheduled reminders with [items] (id, title, body, when).
  static Future<void> sync(List<(int, String, String, DateTime)> items) async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
    final now = DateTime.now();
    for (final (id, title, body, at) in items) {
      if (at.isBefore(now)) continue;
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        title: title,
        body: body,
        payload: 'voice',
        // Inexact needs no special alarm permission; fires within a few minutes.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            'Reminders',
            channelDescription: 'Pending tests and follow-ups',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    }
  }
}
