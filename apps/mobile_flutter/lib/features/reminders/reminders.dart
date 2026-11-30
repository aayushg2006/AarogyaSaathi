import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/notifications.dart';
import '../../core/settings.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../journey/journey_models.dart';

class Reminder {
  Reminder.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      title = j['title'] as String,
      at = DateTime.parse(j['scheduled_at'] as String).toLocal(),
      status = j['status'] as String,
      stepId = j['journey_step_id'] as String?;

  final String id;
  final String title;
  final DateTime at;
  final String status;
  final String? stepId;

  bool get upcoming => status == 'scheduled' && at.isAfter(DateTime.now());

  /// "missed" is shown for a scheduled reminder whose time has passed.
  String get shownStatus =>
      status == 'scheduled' && !upcoming ? 'missed' : status;
}

/// "subah 9:00" style label: 12-hour time with the part of the day in words.
String reminderLabel(AppLang lang, DateTime d) {
  final part = switch (d.hour) {
    < 12 => 'time.morning',
    < 16 => 'time.afternoon',
    < 20 => 'time.evening',
    _ => 'time.night',
  };
  return '${DateFormat('d MMM, EEE', 'en_IN').format(d)} · ${tr(lang, part)} ${DateFormat('h:mm', 'en_IN').format(d)}';
}

/// Upcoming reminders; every load also re-syncs the phone's scheduled notifications.
final remindersProvider = FutureProvider.autoDispose<List<Reminder>>((
  ref,
) async {
  if (!AppConfig.hasSupabase) return const [];
  final r = await ref
      .watch(apiClientProvider)
      .get<Map<String, dynamic>>('/api/v1/reminders');
  final list = [
    for (final x in (r.data!['reminders'] as List))
      Reminder.fromJson(Map<String, dynamic>.from(x as Map)),
  ];
  final lang = ref.read(langProvider);
  await Notifications.sync([
    for (final x in list.where((x) => x.upcoming))
      (x.id.hashCode & 0x7fffffff, x.title, tr(lang, 'reminder.body'), x.at),
  ]);
  return list;
});

/// Date + time pickers -> confirm sheet -> save -> schedule.
Future<void> setReminderFlow(
  BuildContext context,
  WidgetRef ref,
  JourneyStep step,
) => setReminderFor(
  context,
  ref,
  title: step.title,
  stepId: step.id,
  due: step.due,
);

/// Same flow for any title (a step, or something the patient typed).
Future<void> setReminderFor(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  String? stepId,
  DateTime? due,
}) async {
  final lang = ref.read(langProvider);
  final hour = ref.read(settingsProvider).reminderHour;
  final now = DateTime.now();
  final day = await showDatePicker(
    context: context,
    initialDate: due != null && due.isAfter(now)
        ? due
        : now.add(const Duration(days: 1)),
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: now.add(const Duration(days: 365)),
  );
  if (day == null || !context.mounted) return;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: hour, minute: 0),
  );
  if (time == null || !context.mounted) return;
  final when = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  if (when.isBefore(now)) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr(lang, 'reminder.past'))));
    return;
  }
  final ok = await showConfirmSheet(
    context,
    title: tr(lang, 'confirm.title'),
    rows: [
      (tr(lang, 'reminder.set'), title),
      (tr(lang, 'reminder.when'), reminderLabel(lang, when)),
    ],
    source: tr(lang, 'source.you'),
    yesLabel: tr(lang, 'confirm.yes'),
    noLabel: tr(lang, 'confirm.no'),
  );
  if (!ok || !context.mounted) return;
  final allowed = await Notifications.ensurePermission();
  try {
    String two(int n) => n.toString().padLeft(2, '0');
    final created = await ref
        .read(apiClientProvider)
        .post<Map<String, dynamic>>(
          '/api/v1/reminders',
          data: {
            'title': title,
            'scheduled_at':
                '${when.year}-${two(when.month)}-${two(when.day)}T${two(when.hour)}:${two(when.minute)}:00',
            'journey_step_id': ?stepId,
          },
        );
    if (!allowed) {
      // Honest: the list keeps it, the phone will not ring.
      await ref
          .read(apiClientProvider)
          .patch<void>(
            '/api/v1/reminders/${created.data!['id']}',
            data: {'status': 'permission_unavailable'},
          );
    }
    ref.invalidate(remindersProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(lang, allowed ? 'reminder.saved' : 'reminder.noPermission'),
          ),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'voice.err.network'))));
    }
  }
}

Future<void> cancelReminder(
  BuildContext context,
  WidgetRef ref,
  Reminder r,
) async {
  final lang = ref.read(langProvider);
  final ok = await showConfirmSheet(
    context,
    title: tr(lang, 'reminder.cancel'),
    rows: [(r.title, reminderLabel(lang, r.at))],
    source: tr(lang, 'source.you'),
    yesLabel: tr(lang, 'confirm.yes'),
    noLabel: tr(lang, 'confirm.no'),
  );
  if (!ok) return;
  try {
    await ref
        .read(apiClientProvider)
        .patch<void>(
          '/api/v1/reminders/${r.id}',
          data: {'status': 'cancelled'},
        );
    ref.invalidate(remindersProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr(lang, 'reminder.cancelled'))));
    }
  } catch (_) {}
}

Future<void> completeReminder(WidgetRef ref, Reminder r) async {
  try {
    await ref
        .read(apiClientProvider)
        .patch<void>(
          '/api/v1/reminders/${r.id}',
          data: {'status': 'completed'},
        );
    ref.invalidate(remindersProvider);
  } catch (_) {}
}
