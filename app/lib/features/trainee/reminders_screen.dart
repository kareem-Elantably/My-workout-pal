import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/local_notifications.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../data/social_repository.dart';
import '../../l10n/gen/app_localizations.dart';

final remindersProvider = FutureProvider.autoDispose<List<Reminder>>((ref) => ref.watch(socialRepositoryProvider).reminders());

String reminderTitle(AppLocalizations l10n, Reminder r) => switch (r.kind) {
      'workout' => l10n.reminderWorkout,
      'meal' => r.label ?? l10n.mealTime(r.mealSlot ?? 1),
      'milestone' => l10n.reminderMilestone,
      _ => l10n.reminderDailyLog,
    };

/// Notification text for each reminder.
(String, String) reminderText(AppLocalizations l10n, Reminder r) => switch (r.kind) {
      'workout' => (l10n.reminderWorkoutTitle, l10n.reminderWorkoutBody),
      'meal' => (l10n.reminderMealTitle(r.label ?? l10n.mealTime(r.mealSlot ?? 1)), l10n.reminderMealBody),
      'milestone' => (l10n.reminderMilestoneTitle, l10n.reminderMilestoneBody),
      _ => (l10n.nNoDataTitle, l10n.nNoDataBody),
    };

/// Schedules the reminders on this phone; called on start and after changes.
/// With all notifications off, every reminder is cancelled.
Future<void> syncReminders(WidgetRef ref, AppLocalizations l10n) async {
  final settings = await ref.read(userSettingsProvider.future);
  final reminders = settings.notificationsOn ? await ref.read(socialRepositoryProvider).reminders() : const <Reminder>[];
  await LocalNotifications.instance.scheduleReminders(reminders, (r) => reminderText(l10n, r));
}

/// The trainee's reminders on this phone: one per meal, plus workout,
/// check-in and daily log, each with its own time and on/off switch. Until
/// changed, the defaults apply (meal times from the plan or the sign-up).
class ReminderTiles extends ConsumerWidget {
  const ReminderTiles({super.key, required this.enabled});

  /// False while all notifications are off.
  final bool enabled;

  Future<void> _save(BuildContext context, WidgetRef ref, Reminder r, {String? time, bool? on}) async {
    try {
      await ref.read(socialRepositoryProvider).saveReminder(
            kind: r.kind,
            mealSlot: r.mealSlot,
            time: time ?? r.time ?? '09:00',
            enabled: on ?? r.enabled,
          );
      ref.invalidate(remindersProvider);
      if (!context.mounted) return;
      final l10n = context.l10n;
      await LocalNotifications.instance.requestPermission();
      await syncReminders(ref, l10n);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return ref.watch(remindersProvider).when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => ListTile(
            title: Text(errorMessage(context, e)),
            trailing: TextButton(onPressed: () => ref.invalidate(remindersProvider), child: Text(l10n.retry)),
          ),
          data: (list) => Column(children: [
            for (final r in list)
              SwitchListTile(
                title: Text(reminderTitle(l10n, r)),
                subtitle: InkWell(
                  onTap: !enabled
                      ? null
                      : () async {
                          final parts = (r.time ?? '09:00').split(':');
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
                          );
                          if (picked != null && context.mounted) {
                            final time = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                            await _save(context, ref, r, time: time, on: true);
                          }
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      r.time == null ? l10n.setTime : '${r.time}  ✎',
                      style: TextStyle(color: enabled ? Theme.of(context).colorScheme.primary : null),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                ),
                value: r.enabled,
                onChanged: enabled ? (on) => _save(context, ref, r, on: on) : null,
              ),
          ]),
        );
  }
}
