import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/plan_models.dart';

/// One exercise of a logged workout, with its sets in order.
class HistoryExercise {
  const HistoryExercise({required this.exercise, required this.sets});

  final Exercise exercise;
  final List<SetLog> sets;
}

class HistoryWorkout {
  const HistoryWorkout({required this.dayNumber, required this.dayName, required this.exercises, this.note, this.finished = false});

  final int dayNumber;

  /// The plan day's name, e.g. "Pull".
  final String dayName;
  final List<HistoryExercise> exercises;
  final String? note;
  final bool finished;
}

/// A planned (or logged) meal on a day and what the trainee did with it.
class HistoryMeal {
  const HistoryMeal({required this.name, required this.eaten, this.optionLabel, this.changeNote, this.countsForStreak = true});

  final String name;
  final bool eaten;
  final String? optionLabel;

  /// "Did you change anything?"
  final String? changeNote;
  final bool countsForStreak;
}

/// Everything a trainee logged on one date.
class HistoryDay {
  const HistoryDay({required this.date, this.workout, this.meals = const [], this.mealsTotal = 0, this.mealsDone = 0});

  final DateTime date;
  final HistoryWorkout? workout;
  final List<HistoryMeal> meals;

  /// Meals that count for the streak (snacks don't).
  final int mealsTotal;
  final int mealsDone;

  bool get trained => workout != null;
  bool get allMealsDone => mealsTotal > 0 && mealsDone >= mealsTotal;
  bool get isEmpty => workout == null && meals.every((m) => !m.eaten);
}

/// A trainee's days for their coach (or themselves): workout with every
/// set, and meals with the option eaten and notes. Newest day first.
class HistoryRepository {
  HistoryRepository(this._client);

  final SupabaseClient _client;

  Future<List<HistoryDay>> days(String traineeId, {required DateTime from, required DateTime to}) async {
    final results = await Future.wait<Object?>([
      _client
          .from('workout_sessions')
          .select('session_date, note, completed_at, workout_day:workout_days(day_number, name), '
              'set_logs(id, day_exercise_id, set_number, reps, weight_kg, duration_seconds, distance_m, created_at, '
              'exercise:exercises(id, name_en, name_ar, tracking, category, equipment))')
          .eq('trainee_id', traineeId)
          .gte('session_date', isoDate(from))
          .lte('session_date', isoDate(to)),
      _client
          .from('meal_logs')
          .select('meal_id, log_date, change_note, meal:meals(name, sort_order, counts_for_streak), option:meal_options(label)')
          .eq('trainee_id', traineeId)
          .gte('log_date', isoDate(from))
          .lte('log_date', isoDate(to)),
      _client
          .from('nutrition_plans')
          .select(NutritionPlan.select)
          .eq('trainee_id', traineeId)
          .isFilter('archived_on', null)
          .maybeSingle(),
    ]);
    final planRow = results[2] as Map<String, dynamic>?;
    return assemble(
      from: from,
      to: to,
      sessionRows: (results[0] as List).cast<Map<String, dynamic>>(),
      mealLogRows: (results[1] as List).cast<Map<String, dynamic>>(),
      plan: planRow == null ? null : NutritionPlan.fromJson(planRow),
    );
  }

  /// Builds the days from the query rows, newest first.
  @visibleForTesting
  static List<HistoryDay> assemble({
    required DateTime from,
    required DateTime to,
    required List<Map<String, dynamic>> sessionRows,
    required List<Map<String, dynamic>> mealLogRows,
    NutritionPlan? plan,
  }) {
    final sessions = {for (final row in sessionRows) row['session_date'] as String: row};
    final mealLogs = <String, List<Map<String, dynamic>>>{};
    for (final row in mealLogRows) {
      mealLogs.putIfAbsent(row['log_date'] as String, () => []).add(row);
    }
    final days = <HistoryDay>[];
    for (var day = dateOnly(to); !day.isBefore(dateOnly(from)); day = DateTime(day.year, day.month, day.day - 1)) {
      final key = isoDate(day);
      final session = sessions[key];
      final meals = _meals(plan?.versionOn(day)?.meals ?? const [], mealLogs[key] ?? const []);
      final counted = meals.where((m) => m.countsForStreak);
      days.add(HistoryDay(
        date: day,
        workout: session == null ? null : _workout(session),
        meals: meals,
        mealsTotal: counted.length,
        mealsDone: counted.where((m) => m.eaten).length,
      ));
    }
    return days;
  }

  static HistoryWorkout _workout(Map<String, dynamic> row) {
    final day = row['workout_day'] as Map<String, dynamic>?;
    final sets = (row['set_logs'] as List).cast<Map<String, dynamic>>()
      ..sort((a, b) => (a['created_at'] as String).compareTo(b['created_at'] as String));
    // Exercises in the order they were done; a plan slot done twice stays two entries.
    final byDayExercise = <String, (Exercise, List<SetLog>)>{};
    for (final s in sets) {
      byDayExercise
          .putIfAbsent(s['day_exercise_id'] as String, () => (Exercise.fromJson(s['exercise'] as Map<String, dynamic>), []))
          .$2
          .add(SetLog.fromJson(s));
    }
    return HistoryWorkout(
      dayNumber: day?['day_number'] as int? ?? 0,
      dayName: day?['name'] as String? ?? '',
      note: row['note'] as String?,
      finished: row['completed_at'] != null,
      exercises: [
        for (final (exercise, list) in byDayExercise.values)
          HistoryExercise(exercise: exercise, sets: list..sort((a, b) => a.setNumber.compareTo(b.setNumber))),
      ],
    );
  }

  /// The day's planned meals with what was eaten, plus logged meals that are
  /// no longer in the plan (an older version).
  static List<HistoryMeal> _meals(List<Meal> planned, List<Map<String, dynamic>> logs) {
    final logByMeal = {for (final log in logs) log['meal_id'] as String: log};
    HistoryMeal fromLog(Map<String, dynamic> log, {String? name, bool? counts}) {
      final meal = log['meal'] as Map<String, dynamic>?;
      return HistoryMeal(
        name: name ?? meal?['name'] as String? ?? '',
        eaten: true,
        optionLabel: (log['option'] as Map<String, dynamic>?)?['label'] as String?,
        changeNote: log['change_note'] as String?,
        countsForStreak: counts ?? meal?['counts_for_streak'] as bool? ?? true,
      );
    }

    final plannedIds = {for (final m in planned) m.id};
    return [
      for (final meal in planned)
        logByMeal[meal.id] == null
            ? HistoryMeal(name: meal.name, eaten: false, countsForStreak: meal.countsForStreak)
            : fromLog(logByMeal[meal.id]!, name: meal.name, counts: meal.countsForStreak),
      for (final log in logs.where((l) => !plannedIds.contains(l['meal_id'])).toList()
        ..sort((a, b) => ((a['meal'] as Map?)?['sort_order'] as int? ?? 0).compareTo((b['meal'] as Map?)?['sort_order'] as int? ?? 0)))
        fromLog(log),
    ];
  }
}
