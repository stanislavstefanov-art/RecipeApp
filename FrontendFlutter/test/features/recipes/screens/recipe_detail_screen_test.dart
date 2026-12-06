import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';
import 'package:recipes_flutter/features/recipes/providers/recipes_providers.dart';
import 'package:recipes_flutter/features/recipes/screens/recipe_detail_screen.dart';

import '../../../support/pump_app.dart';
import '../../../support/recipe_fixtures.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  testWidgets('shows ingredients, ordered steps and attributes', (tester) async {
    await RecipesRepository(db).applyPull(
      upserts: [recipeDto(name: 'Soup', ingredients: ['Carrot'], steps: ['Chop', 'Boil'])],
      removeIds: {},
    );

    await pumpScreen(tester, const RecipeDetailScreen(recipeId: 'r1'),
        overrides: [recipesRepositoryProvider.overrideWithValue(RecipesRepository(db))]);
    await tester.pumpAndSettle();

    expect(find.text('Soup'), findsWidgets);
    expect(find.textContaining('Carrot'), findsOneWidget);
    expect(find.text('Chop'), findsOneWidget);
    expect(find.text('Boil'), findsOneWidget);
    expect(find.textContaining('Main dish'), findsOneWidget);
    expect(find.textContaining('Dinner'), findsOneWidget);

    await unmountScreen(tester);
  });

  testWidgets('missing recipe shows not-found state', (tester) async {
    await pumpScreen(tester, const RecipeDetailScreen(recipeId: 'nope'),
        overrides: [recipesRepositoryProvider.overrideWithValue(RecipesRepository(db))]);
    await tester.pumpAndSettle();

    expect(find.text('This recipe is no longer available.'), findsOneWidget);

    await unmountScreen(tester);
  });

  testWidgets('renders in Bulgarian', (tester) async {
    await RecipesRepository(db).applyPull(upserts: [recipeDto()], removeIds: {});

    await pumpScreen(tester, const RecipeDetailScreen(recipeId: 'r1'),
        locale: 'bg', overrides: [recipesRepositoryProvider.overrideWithValue(RecipesRepository(db))]);
    await tester.pumpAndSettle();

    expect(find.text('Съставки'), findsOneWidget);
    expect(find.textContaining('Основно ястие'), findsOneWidget);

    await unmountScreen(tester);
  });
}
