import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/ai/api/ai_api.dart';
import 'package:recipes_flutter/features/ai/api/ai_models.dart';
import 'package:recipes_flutter/features/ai/providers/ai_providers.dart';
import 'package:recipes_flutter/features/ai/screens/suggest_plan_screen.dart';
import 'package:recipes_flutter/features/people/api/reference_dto.dart';
import 'package:recipes_flutter/features/people/data/reference_repository.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';

import '../../support/edit_harness.dart';
import '../../support/fake_ai.dart';
import 'suggest_plan_test.dart' show suggestionOf, entry;

class _MockClient extends Mock implements ApiClient {}

void main() {
  test('the quick suggestion sends the options; the other modes send none', () async {
    final client = _MockClient();
    when(() => client.postJson(any(), any())).thenAnswer((_) async => {'name': 'Week', 'entries': [], 'confidence': 0.5, 'needsReview': false});
    const request = (name: 'Week', householdId: 'h1', startDate: '2026-12-08', days: 7, mealTypes: [2, 3]);
    const options = PlanOptions(
      source: 'imported',
      origin: 'home',
      priorityIngredients: ['eggs'],
      personsPerMealType: {
        3: ['elena'],
      },
    );

    await HttpAiApi(client).suggestPlan(request, multiAgent: false, options: options);
    await HttpAiApi(client).suggestPlan(request, multiAgent: true, options: options);

    verify(() => client.postJson('/api/meal-plans/suggest', {
          'name': 'Week',
          'householdId': 'h1',
          'startDate': '2026-12-08',
          'numberOfDays': 7,
          'mealTypes': [2, 3],
          'recipeSource': 'imported',
          'recipeOrigin': 'home',
          'personsPerMealType': {
            '3': ['elena'],
          },
          'priorityIngredients': ['eggs'],
        })).called(1);
    verify(() => client.postJson('/api/meal-plans/suggest/multi-agent', {
          'name': 'Week',
          'householdId': 'h1',
          'startDate': '2026-12-08',
          'numberOfDays': 7,
          'mealTypes': [2, 3],
        })).called(1);
  });

  group('screen', () {
    late AppDatabase db;
    late FakeAiApi ai;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      ai = FakeAiApi()..suggestion = suggestionOf([entry('r1', '2026-12-09', 3)]);
      await ReferenceRepository(db).replaceAll(ReferenceData(
        serverTime: DateTime.utc(2026, 12, 7),
        households: const [ReferenceHouseholdDto(id: 'h1', name: 'Home', personIds: ['elena', 'milo'])],
        persons: const [
          ReferencePersonDto(id: 'elena', name: 'Elena', dietaryPreferences: [], healthConcerns: []),
          ReferencePersonDto(id: 'milo', name: 'Milo', dietaryPreferences: [], healthConcerns: []),
        ],
        products: const [],
      ));
    });
    tearDown(() => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}));

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpRouted(
        tester,
        [GoRoute(path: '/plans', builder: (_, _) => SuggestPlanScreen(clock: () => DateTime(2026, 12, 8)))],
        '/plans',
        <Override>[
          aiApiProvider.overrideWithValue(ai),
          referenceRepositoryProvider.overrideWithValue(ReferenceRepository(db)),
          recipesRepositoryProvider.overrideWithValue(RecipesRepository(db)),
          syncControllerProvider.overrideWith(FakeSyncController.new),
        ],
      );
      await tester.pumpAndSettle();
    }

    testWidgets('untouched options still send "everything"; people are left in unless unticked', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('suggest-go')));
      await tester.pumpAndSettle();

      final o = ai.lastOptions!;
      expect((o.source, o.origin), ('all', 'all'));
      expect(o.priorityIngredients, isEmpty);
      expect(o.personsPerMealType, isEmpty);
      await unmountAll(tester);
    });

    testWidgets('source, kind, priority ingredients and who eats dinner are all sent', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('suggest-source')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Imported only').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('suggest-origin')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrowed').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('suggest-priority')), 'eggs');
      await tester.tap(find.byKey(const Key('suggest-priority-add')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('who-3-milo')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('suggest-go')));
      await tester.pumpAndSettle();

      final o = ai.lastOptions!;
      expect((o.source, o.origin), ('imported', 'borrowed'));
      expect(o.priorityIngredients, ['eggs']);
      expect(o.personsPerMealType, {
        3: ['elena'],
      });
      await unmountAll(tester);
    });

    testWidgets('the other modes do not show the options', (tester) async {
      await open(tester);

      await tester.tap(find.text('Several assistants'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('suggest-source')), findsNothing);
      await unmountAll(tester);
    });
  });
}
