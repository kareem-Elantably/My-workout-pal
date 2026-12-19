import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../../data/settings_repository.dart';
import '../trainee/reminders_screen.dart';
import 'notifications_button.dart';

/// Push notification types each role receives (the rest never reach them).
const _pushTypesByRole = {
  AppRole.trainee: [
    'chat_message',
    'custom',
    'plan_ready',
    'milestone_due',
    'no_data_today',
    'subscription_recorded',
    'subscription_ending',
  ],
  AppRole.coach: ['chat_message', 'trainee_assigned', 'milestone_uploaded', 'custom'],
  AppRole.admin: ['subscription_ending', 'custom'],
};

final _notificationTypesProvider =
    FutureProvider.autoDispose((ref) => ref.watch(settingsRepositoryProvider).notificationTypes());

Future<void> _saveSettings(BuildContext context, WidgetRef ref, UserSettings settings) async {
  try {
    await ref.read(userSettingsProvider.notifier).save(settings);
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// One place for every notification choice: all on/off, the phone's
/// reminders (trainees: time and on/off each), and each kind of push.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final role = AppRole.fromKey(rolePath(context).substring(1)) ?? AppRole.trainee;
    final settingsValue = ref.watch(userSettingsProvider);
    final types = ref.watch(_notificationTypesProvider).value ?? const <NotificationType>[];
    final byKey = {for (final t in types) t.key: t};
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationSettings)),
      body: AsyncBody(
        value: settingsValue,
        onRetry: () => ref.invalidate(userSettingsProvider),
        builder: (settings) {
          final on = settings.notificationsOn;
          Future<void> setAll(bool value) async {
            await _saveSettings(context, ref, settings.copyWith(notificationsOn: value));
            if (role == AppRole.trainee && context.mounted) await syncReminders(ref, context.l10n).catchError((_) {});
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              SwitchListTile(
                secondary: Icon(on ? Icons.notifications_active_outlined : Icons.notifications_off_outlined),
                title: Text(l10n.allNotifications, style: Theme.of(context).textTheme.titleMedium),
                subtitle: Text(on ? l10n.allNotificationsOnHint : l10n.allNotificationsOffHint),
                value: on,
                onChanged: setAll,
              ),
              if (role == AppRole.trainee) ...[
                const Divider(),
                SectionTitle(l10n.reminders),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(l10n.remindersHint)),
                ReminderTiles(enabled: on),
              ],
              const Divider(),
              SectionTitle(l10n.pushNotifications),
              for (final key in _pushTypesByRole[role]!)
                if (byKey[key] case final type?)
                  SwitchListTile(
                    title: Text(localized(context, type.nameEn, type.nameAr)),
                    value: !settings.mutedTypes.contains(key),
                    onChanged: on
                        ? (value) => _saveSettings(
                              context,
                              ref,
                              settings.copyWith(
                                mutedTypes: value ? ({...settings.mutedTypes}..remove(key)) : {...settings.mutedTypes, key},
                              ),
                            )
                        : null,
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// Weight unit and +/- step, from the workout screen or More.
Future<void> showWeightSettings(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const SafeArea(child: _WeightSettings()),
    );

class _WeightSettings extends ConsumerWidget {
  const _WeightSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(userSettingsProvider).value ?? const UserSettings();
    final unit = weightUnitLabel(context, settings.weightUnit);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.weightSettings, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Text(l10n.weightUnit, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<WeightUnit>(
            segments: [
              ButtonSegment(value: WeightUnit.kg, label: Text(l10n.kilograms)),
              ButtonSegment(value: WeightUnit.lb, label: Text(l10n.pounds)),
            ],
            selected: {settings.weightUnit},
            onSelectionChanged: (s) => _saveSettings(context, ref, settings.copyWith(weightUnit: s.first)),
          ),
          const SizedBox(height: 20),
          Text(l10n.weightStep, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<num>(
            segments: [
              ButtonSegment(value: 1, label: Text('1 $unit', textDirection: TextDirection.ltr)),
              ButtonSegment(value: 2.5, label: Text('2.5 $unit', textDirection: TextDirection.ltr)),
            ],
            selected: {settings.weightStep},
            onSelectionChanged: (s) => _saveSettings(context, ref, settings.copyWith(weightStep: s.first)),
          ),
          const SizedBox(height: 16),
          Text(l10n.weightSettingsHint, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
