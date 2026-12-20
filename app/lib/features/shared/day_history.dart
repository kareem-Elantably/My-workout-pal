import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/motion.dart';
import '../../core/plan_models.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../../data/history_repository.dart';
import '../../data/settings_repository.dart';

/// Days shown per page; "Show older days" adds another page.
const historyPageDays = 14;

final dayHistoryProvider = FutureProvider.autoDispose.family<List<HistoryDay>, (String, int)>((ref, key) {
  final (traineeId, days) = key;
  final to = today();
  return ref.watch(historyRepositoryProvider).days(traineeId, from: to.subtract(Duration(days: days - 1)), to: to);
});

/// A trainee's days, newest first. Each day shows at a glance whether they
/// trained (green tick) and ate their meals; open it to see the workout
/// with every set's weight and reps, the meals with the option eaten, and
/// the notes.
class DayHistoryView extends ConsumerStatefulWidget {
  const DayHistoryView({super.key, required this.traineeId});

  final String traineeId;

  @override
  ConsumerState<DayHistoryView> createState() => _DayHistoryViewState();
}

class _DayHistoryViewState extends ConsumerState<DayHistoryView> {
  int _days = historyPageDays;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final key = (widget.traineeId, _days);
    final unit = (ref.watch(userSettingsProvider).value ?? const UserSettings()).weightUnit;
    return AsyncBody(
      value: ref.watch(dayHistoryProvider(key)),
      onRetry: () => ref.invalidate(dayHistoryProvider(key)),
      builder: (days) => RefreshIndicator(
        onRefresh: () => ref.refresh(dayHistoryProvider(key).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
          children: [
            for (final (i, day) in days.indexed)
              EntranceAnimation(
                key: ValueKey(day.date),
                index: i,
                child: _DayCard(day: day, unit: unit, initiallyExpanded: i == 0 && !day.isEmpty),
              ),
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                icon: const Icon(Icons.history),
                label: Text(l10n.showOlderDays),
                onPressed: () => setState(() => _days += historyPageDays),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.unit, required this.initiallyExpanded});

  final HistoryDay day;
  final WeightUnit unit;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final ago = today().difference(day.date).inDays;
    final date = switch (ago) {
      0 => l10n.today,
      1 => l10n.yesterday,
      _ => DateFormat.MMMEd(Localizations.localeOf(context).toString()).format(day.date),
    };
    final workout = day.workout;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey(day.date),
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        leading: _StatusIcon(day: day),
        title: Text(date, style: theme.textTheme.titleMedium),
        subtitle: Text([
          workout == null ? l10n.noWorkout : l10n.trainedDay(workout.dayName.isEmpty ? l10n.dayNumber(workout.dayNumber) : workout.dayName),
          if (day.mealsTotal > 0) l10n.mealsDone(day.mealsDone, day.mealsTotal),
        ].join(' · ')),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (day.isEmpty) Text(l10n.nothingLoggedThisDay, style: theme.textTheme.bodyMedium),
          if (workout != null) _WorkoutSection(workout: workout, unit: unit),
          if (day.meals.isNotEmpty) _MealsSection(meals: day.meals),
        ],
      ),
    );
  }
}

/// Green tick when they trained; otherwise a rest/missed hint.
class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.day});

  final HistoryDay day;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    if (day.trained) {
      return Tooltip(message: l10n.trainedThisDay, child: const Icon(Icons.check_circle, color: trainedGreen, size: 30));
    }
    if (day.isEmpty) {
      return Tooltip(message: l10n.nothingLoggedThisDay, child: Icon(Icons.radio_button_unchecked, color: scheme.outline, size: 30));
    }
    return Tooltip(message: l10n.noWorkout, child: Icon(Icons.hotel, color: scheme.outline, size: 30));
  }
}

class _WorkoutSection extends StatelessWidget {
  const _WorkoutSection({required this.workout, required this.unit});

  final HistoryWorkout workout;
  final WeightUnit unit;

  String _set(BuildContext context, SetLog s) {
    final l10n = context.l10n;
    return [
      if (s.weightKg != null) formatWeight(context, s.weightKg!, unit),
      if (s.reps != null) s.weightKg != null ? '× ${s.reps}' : l10n.repsCount(s.reps!),
      if (s.distanceM != null) s.distanceM! >= 1000 ? '${formatNum(s.distanceM! / 1000)} ${l10n.km}' : '${formatNum(s.distanceM)} m',
      if (s.durationSeconds != null)
        s.durationSeconds! >= 60 && s.durationSeconds! % 60 == 0
            ? '${s.durationSeconds! ~/ 60} ${l10n.minutesShort}'
            : '${s.durationSeconds} ${l10n.secondsShort}',
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const Icon(Icons.fitness_center, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${l10n.dayNumber(workout.dayNumber)} · ${workout.dayName}',
              style: theme.textTheme.titleSmall,
            ),
          ),
        ]),
        const SizedBox(height: 8),
        for (final e in workout.exercises)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(e.exercise.name(context), style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                for (final s in e.sets)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8, top: 2),
                    child: Row(children: [
                      SizedBox(width: 64, child: Text(l10n.setNumber(s.setNumber), style: theme.textTheme.bodySmall)),
                      Text(_set(context, s), style: theme.textTheme.bodyMedium, textDirection: TextDirection.ltr),
                    ]),
                  ),
              ],
            ),
          ),
        if (workout.note != null) _Note(workout.note!),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _MealsSection extends StatelessWidget {
  const _MealsSection({required this.meals});

  final List<HistoryMeal> meals;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        Row(children: [
          const Icon(Icons.restaurant, size: 20),
          const SizedBox(width: 8),
          Text(l10n.meals, style: theme.textTheme.titleSmall),
        ]),
        const SizedBox(height: 4),
        for (final m in meals)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  m.eaten ? Icons.check_circle : Icons.cancel_outlined,
                  size: 20,
                  color: m.eaten ? trainedGreen : theme.colorScheme.outline,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          m.name,
                          if (m.optionLabel != null) l10n.optionLabel(m.optionLabel!),
                          if (!m.eaten) l10n.notEaten,
                        ].join(' · '),
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (m.changeNote != null) _Note(m.changeNote!),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text('💬 $text', style: Theme.of(context).textTheme.bodyMedium),
      );
}
