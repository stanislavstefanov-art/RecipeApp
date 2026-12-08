import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/features/shopping/api/list_fill_api.dart';

class _MockClient extends Mock implements ApiClient {}

void main() {
  test('a meal plan fills the list through the regenerate route, so running it twice never doubles quantities', () async {
    final client = _MockClient();
    when(() => client.postJson(any(), any())).thenAnswer((_) async => null);

    await HttpListFillApi(client).addMealPlan('l1', 'p1');

    verify(() => client.postJson('/api/meal-plans/p1/shopping-lists/l1/regenerate', {})).called(1);
  });

  test('a recipe is added to the list on the recipe route', () async {
    final client = _MockClient();
    when(() => client.postJson(any(), any())).thenAnswer((_) async => null);

    await HttpListFillApi(client).addRecipe('l1', 'r1');

    verify(() => client.postJson('/api/shopping-lists/l1/recipes/r1', {})).called(1);
  });
}
