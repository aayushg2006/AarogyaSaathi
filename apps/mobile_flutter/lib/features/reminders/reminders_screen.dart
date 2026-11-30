import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/colors.dart';
import '../../app/theme/tokens.dart';
import '../../core/strings.dart';
import '../../core/widgets/widgets.dart';
import '../journey/journey_models.dart';
import '../journey/journey_screen.dart' show dueLabel;
import '../notifications/notifications.dart';
import 'reminders.dart';

/// "Reminders" tab: everything the phone will remind about, plus what was missed.
/// New reminders go through the same date/time pickers and confirm sheet.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final lang = ref.read(langProvider);
    final open = (ref.read(journeyProvider).value ?? const <JourneyStep>[])
        .where((s) => s.isOpen && !s.isDemo && s.id != null)
        .toList();
    final typed = TextEditingController();
    // A step, or a typed title ('' = the "something else" row was chosen).
    final choice = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AsColors.card,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AsSpace.page,
            AsSpace.md,
            AsSpace.page,
            AsSpace.md + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(lang, 'reminders.pick'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AsSpace.sm),
                for (final s in open)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.radio_button_unchecked,
                      color: AsColors.neel,
                    ),
                    title: Text(s.title),
                    subtitle: Text(dueLabel(lang, s.due)),
                    onTap: () => Navigator.pop(context, s),
                  ),
                const SizedBox(height: AsSpace.sm),
                Text(
                  tr(lang, 'reminders.other'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AsSpace.xs),
                TextField(
                  controller: typed,
                  maxLength: 80,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    hintText: tr(lang, 'reminders.titleHint'),
                  ),
                  onSubmitted: (v) {
                    if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
                  },
                ),
                FilledButton(
                  onPressed: () {
                    final v = typed.text.trim();
                    if (v.isNotEmpty) Navigator.pop(context, v);
                  },
                  child: Text(tr(lang, 'reminders.add')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice is JourneyStep) {
      await setReminderFlow(context, ref, choice);
    } else if (choice is String) {
      await setReminderFor(context, ref, title: choice);
    }
    ref.invalidate(notificationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final t = Theme.of(context).textTheme;
    final async = ref.watch(remindersProvider);
    final all = async.value ?? const <Reminder>[];
    final upcoming = all.where((r) => r.upcoming).toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    final past = all.where((r) => !r.upcoming).toList()
      ..sort((a, b) => b.at.compareTo(a.at));

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(lang, 'reminders.title')),
        actions: const [NotificationBell()],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(remindersProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AsSpace.page,
            AsSpace.sm,
            AsSpace.page,
            120,
          ),
          children: [
            FilledButton.icon(
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.alarm_add_outlined),
              label: Text(tr(lang, 'reminders.add')),
            ),
            if (async.isLoading && all.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AsSpace.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (all.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AsSpace.lg),
                child: PaperCard(
                  child: Text(tr(lang, 'reminders.empty'), style: t.bodyLarge),
                ),
              ),
            if (upcoming.isNotEmpty) ...[
              SectionHeader(tr(lang, 'reminders.upcoming')),
              for (final r in upcoming) ...[
                _ReminderCard(
                  reminder: r,
                  lang: lang,
                  highlight: r == upcoming.first,
                ),
                const SizedBox(height: AsSpace.sm),
              ],
            ],
            if (past.isNotEmpty) ...[
              SectionHeader(tr(lang, 'reminders.past')),
              for (final r in past) ...[
                _ReminderCard(reminder: r, lang: lang),
                const SizedBox(height: AsSpace.sm),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ReminderCard extends ConsumerWidget {
  const _ReminderCard({
    required this.reminder,
    required this.lang,
    this.highlight = false,
    this.readOnly = false,
  });

  final Reminder reminder;
  final AppLang lang;
  final bool highlight;
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final r = reminder;
    final shown = r.shownStatus;
    return PaperCard(
      accent: highlight
          ? AsColors.haldi
          : shown == 'missed'
          ? AsColors.mitti
          : null,
      child: Row(
        children: [
          Icon(
            r.upcoming ? Icons.alarm : Icons.alarm_off_outlined,
            color: r.upcoming ? AsColors.mor : AsColors.inkSoft,
          ),
          const SizedBox(width: AsSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.title, style: t.titleSmall),
                Text(reminderLabel(lang, r.at), style: t.bodySmall),
                if (shown != 'scheduled')
                  Text(
                    tr(lang, 'reminder.status.$shown'),
                    style: t.labelMedium?.copyWith(
                      color: shown == 'missed'
                          ? AsColors.mitti
                          : AsColors.inkSoft,
                    ),
                  ),
              ],
            ),
          ),
          if (!readOnly && (r.status == 'scheduled'))
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (v) => v == 'done'
                  ? completeReminder(ref, r)
                  : cancelReminder(context, ref, r),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'done',
                  child: Text(tr(lang, 'reminders.markDone')),
                ),
                PopupMenuItem(
                  value: 'cancel',
                  child: Text(tr(lang, 'reminder.cancel')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Read-only reminder row, used in the family section.
class ReminderTile extends StatelessWidget {
  const ReminderTile({super.key, required this.reminder, required this.lang});

  final Reminder reminder;
  final AppLang lang;

  @override
  Widget build(BuildContext context) =>
      _ReminderCard(reminder: reminder, lang: lang, readOnly: true);
}
