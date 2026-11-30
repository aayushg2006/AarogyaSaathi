import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';

/// One line in the notifications panel (built by the API from saved data).
class AppNotice {
  AppNotice.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      kind = j['kind'] as String,
      title = j['title'] as String? ?? '',
      at = DateTime.tryParse(j['at'] as String? ?? '')?.toLocal(),
      route = j['route'] as String? ?? '/today',
      patientName = j['patient_name'] as String?;

  final String id;
  final String kind;
  final String title;
  final DateTime? at;
  final String route;
  final String? patientName;

  bool get urgent => const {
    'step_overdue',
    'family_step_overdue',
    'reminder_missed',
    'awaiting_confirm',
  }.contains(kind);

  IconData get icon => switch (kind) {
    'step_overdue' || 'step_due_soon' => Icons.event_note_outlined,
    'reminder_soon' || 'reminder_missed' => Icons.alarm,
    'report_saved' => Icons.biotech_outlined,
    'prescription_saved' => Icons.description_outlined,
    'awaiting_confirm' => Icons.help_outline,
    'helper_joined' => Icons.group_add_outlined,
    _ => Icons.favorite_outline, // family items
  };

  String text(AppLang lang) => switch (kind) {
    'family_step_overdue' || 'family_step_due_soon' =>
      '${patientName ?? tr(lang, 'family.someone')}: $title — ${tr(lang, 'notif.$kind')}',
    'awaiting_confirm' ||
    'report_saved' ||
    'prescription_saved' => tr(lang, 'notif.$kind'),
    _ => '${tr(lang, 'notif.$kind')} $title',
  };
}

const _storage = FlutterSecureStorage();
const _seenKey = 'notifications_seen_at';

final notificationsProvider = FutureProvider.autoDispose<List<AppNotice>>((
  ref,
) async {
  if (!AppConfig.hasSupabase) return const [];
  final r = await ref
      .watch(apiClientProvider)
      .get<Map<String, dynamic>>('/api/v1/notifications');
  return [
    for (final x in (r.data!['items'] as List))
      AppNotice.fromJson(Map<String, dynamic>.from(x as Map)),
  ];
});

/// When the panel was last opened (on this phone). Items after it count as new.
class SeenNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final raw = await _storage.read(key: _seenKey);
      if (raw != null) state = DateTime.tryParse(raw);
    } catch (_) {}
  }

  Future<void> markSeen() async {
    state = DateTime.now();
    try {
      await _storage.write(key: _seenKey, value: state!.toIso8601String());
    } catch (_) {}
  }
}

final seenProvider = NotifierProvider<SeenNotifier, DateTime?>(
  SeenNotifier.new,
);

int unseenCount(List<AppNotice> list, DateTime? seen) => list
    .where(
      (n) =>
          seen == null ||
          n.urgent ||
          (n.at != null &&
              n.at!.isAfter(seen) &&
              n.at!.isBefore(DateTime.now())),
    )
    .length;

/// Bell with a count badge for app bars.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final list = ref.watch(notificationsProvider).value ?? const <AppNotice>[];
    final n = unseenCount(list, ref.watch(seenProvider));
    return IconButton(
      tooltip: tr(lang, 'notif.title'),
      onPressed: () => context.push('/notifications'),
      icon: Badge(
        isLabelVisible: n > 0,
        backgroundColor: AsColors.sindoor,
        label: Text('$n'),
        child: const Icon(Icons.notifications_none, color: AsColors.inkSoft),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(seenProvider.notifier).markSeen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final async = ref.watch(notificationsProvider);
    final list = async.value ?? const <AppNotice>[];
    return Scaffold(
      appBar: AppBar(title: Text(tr(lang, 'notif.title'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(AsSpace.page),
          children: [
            if (async.isLoading && list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AsSpace.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (async.hasError && list.isEmpty)
              PaperCard(child: Text(tr(lang, 'voice.err.network')))
            else if (list.isEmpty)
              PaperCard(
                child: Text(tr(lang, 'notif.empty'), style: t.bodyLarge),
              ),
            for (final n in list) ...[
              PaperCard(
                accent: n.urgent ? AsColors.mitti : null,
                onTap: () {
                  if (n.route == '/voice' ||
                      n.route == '/family' ||
                      n.route == '/notifications') {
                    context.push(n.route);
                  } else {
                    context.go(n.route);
                  }
                },
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      n.icon,
                      color: n.urgent ? AsColors.mitti : AsColors.neel,
                    ),
                    const SizedBox(width: AsSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.text(lang), style: t.titleSmall),
                          if (n.at != null)
                            Text(
                              DateFormat(
                                'd MMM, h:mm a',
                                'en_IN',
                              ).format(n.at!),
                              style: t.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AsColors.inkFaint),
                  ],
                ),
              ),
              const SizedBox(height: AsSpace.sm),
            ],
          ],
        ),
      ),
    );
  }
}
