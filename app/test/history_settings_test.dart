import 'package:fitness_app/core/providers.dart';
import 'package:fitness_app/data/history_repository.dart';
import 'package:fitness_app/data/settings_repository.dart';
import 'package:fitness_app/features/shared/day_history.dart';
import 'package:fitness_app/features/shared/settings_screens.dart';
import 'package:fitness_app/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Map<String, dynamic> _set(String dayExercise, int number, num kg, int reps, String at, String exerciseId, String name) => {
      'id': '$dayExercise-$number',
      'day_exercise_id': dayExercise,
      'set_number': number,
      'reps': reps,
      'weight_kg': kg,
      'duration_seconds': null,
      'distance_m': null,
      'created_at': at,
      'exercise': {'id': exerciseId, 'name_en': name, 'name_ar': null, 'tracking': 'weight_reps'},
    };

List<HistoryDay> _sampleDays() => HistoryRepository.assemble(
      from: DateTime(2026, 12, 18),
      to: DateTime(2026, 12, 19),
      plan: sampleNutritionPlan(),
      sessionRows: [
        {
          'session_date': '2026-12-19',
          'note': 'Felt strong',
          'completed_at': '2026-12-19T10:00:00Z',
          'workout_day': {'day_number': 2, 'name': 'Pull'},
          'set_logs': [
            // Out of order on purpose: rows come back unsorted.
            _set('de-curl', 1, 12, 12, '2026-12-19T09:30:00Z', 'ex-curl', 'Biceps Curl'),
            _set('de-row', 2, 9, 10, '2026-12-19T09:05:00Z', 'ex-row', 'Cable Row'),
            _set('de-row', 1, 5, 10, '2026-12-19T09:00:00Z', 'ex-row', 'Cable Row'),
            _set('de-row', 3, 9, 8, '2026-12-19T09:10:00Z', 'ex-row', 'Cable Row'),
          ],
        },
      ],
      mealLogRows: [
        {
          'meal_id': 'meal-1',
          'log_date': '2026-12-19',
          'change_note': 'No bread',
          'meal': {'name': 'Breakfast', 'sort_order': 1, 'counts_for_streak': true},
          'option': {'label': 'B'},
        },
      ],
    );

void main() {
  setUpAll(registerFallbacks);

  group('HistoryRepository.assemble', () {
    test('every day in the range, newest first, with exercises in the order done and sets in order', () {
      final days = _sampleDays();
      expect(days.map((d) => d.date), [DateTime(2026, 12, 19), DateTime(2026, 12, 18)]);

      final workout = days.first.workout!;
      expect(workout.dayName, 'Pull');
      expect(workout.note, 'Felt strong');
      expect(workout.finished, isTrue);
      expect(workout.exercises.map((e) => e.exercise.nameEn), ['Cable Row', 'Biceps Curl']);
      expect(workout.exercises.first.sets.map((s) => (s.setNumber, s.weightKg)), [(1, 5), (2, 9), (3, 9)]);

      expect(days.last.trained, isFalse);
      expect(days.last.isEmpty, isTrue);
    });

    test('planned meals show what was eaten, the option and the note', () {
      final today = _sampleDays().first;
      expect(today.meals.map((m) => (m.name, m.eaten, m.optionLabel, m.changeNote)), [
        ('Breakfast', true, 'B', 'No bread'),
        ('Lunch', false, null, null),
      ]);
      expect((today.mealsDone, today.mealsTotal), (1, 2));
    });
  });

  testWidgets('the coach sees a green tick on trained days, and each set with its weight', (tester) async {
    final mocks = Mocks();
    when(() => mocks.history.days('trainee-1', from: any(named: 'from'), to: any(named: 'to')))
        .thenAnswer((_) async => _sampleDays());
    await tester.pumpWidget(ProviderScope(
      overrides: mocks.overrides,
      child: localizedApp(const DayHistoryView(traineeId: 'trainee-1')),
    ));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Trained this day'), findsOneWidget);
    expect(find.text('Trained: Pull · Meals 1/2'), findsOneWidget);
    // The newest day is open: every set, the note, and the meals.
    expect(find.text('Cable Row'), findsOneWidget);
    expect(find.text('5 kg × 10'), findsOneWidget);
    expect(find.text('9 kg × 10'), findsOneWidget);
    expect(find.text('9 kg × 8'), findsOneWidget);
    expect(find.text('💬 Felt strong'), findsOneWidget);
    expect(find.text('Breakfast · Option B'), findsOneWidget);
    expect(find.text('💬 No bread'), findsOneWidget);
    expect(find.text('Lunch · Not eaten'), findsOneWidget);
  });

  testWidgets('the day history reads right-to-left in Arabic on a small phone', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final mocks = Mocks();
    when(() => mocks.history.days('trainee-1', from: any(named: 'from'), to: any(named: 'to')))
        .thenAnswer((_) async => _sampleDays());
    await tester.pumpWidget(ProviderScope(
      overrides: mocks.overrides,
      child: localizedApp(const DayHistoryView(traineeId: 'trainee-1'), locale: const Locale('ar')),
    ));
    await tester.pumpAndSettle();

    expect(Directionality.of(tester.element(find.byType(DayHistoryView))), TextDirection.rtl);
    expect(find.text('5 kg × 10'), findsNothing, reason: 'units are in Arabic');
    expect(tester.takeException(), isNull, reason: 'nothing overflows');
  });

  group('notification settings', () {
    late Mocks mocks;

    setUp(() {
      mocks = Mocks();
      when(() => mocks.settings.notificationTypes()).thenAnswer((_) async => const [
            NotificationType(key: 'chat_message', nameEn: 'New message', nameAr: 'رسالة جديدة'),
            NotificationType(key: 'trainee_assigned', nameEn: 'New trainee', nameAr: 'متدرب جديد'),
          ]);
    });

    Future<void> pumpSettings(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      final preferences = await SharedPreferences.getInstance();
      final router = GoRouter(initialLocation: '/coach/notification-settings', routes: [
        GoRoute(
          path: '/coach/notification-settings',
          builder: (_, _) => const NotificationSettingsScreen(),
        ),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          sessionProvider.overrideWith(() => FakeSessionNotifier(SignedIn(sessionData()))),
          ...mocks.overrides,
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ));
      await tester.pumpAndSettle();
    }

    SwitchListTile tile(WidgetTester tester, String title) =>
        tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title));

    testWidgets('one kind of push can be turned off', (tester) async {
      await pumpSettings(tester);
      await tester.tap(find.text('New message'));
      await tester.pumpAndSettle();

      final saved = verify(() => mocks.settings.save(captureAny())).captured.single as UserSettings;
      expect(saved.mutedTypes, {'chat_message'});
      expect(saved.notificationsOn, isTrue);
      expect(tile(tester, 'New message').value, isFalse);
      expect(tile(tester, 'New trainee').value, isTrue);
    });

    testWidgets('turning everything off saves it and greys out each kind', (tester) async {
      await pumpSettings(tester);
      await tester.tap(find.text('All notifications'));
      await tester.pumpAndSettle();

      final saved = verify(() => mocks.settings.save(captureAny())).captured.single as UserSettings;
      expect(saved.notificationsOn, isFalse);
      expect(tile(tester, 'New message').onChanged, isNull);
    });
  });
}
