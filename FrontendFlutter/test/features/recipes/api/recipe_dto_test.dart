import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/features/recipes/api/recipe_dto.dart';

Map<String, dynamic> recipeJson({String id = 'r1', String name = 'Soup', int version = 1}) => {
      'id': id,
      'name': name,
      'ingredients': [
        {'id': 'i1', 'name': 'Salt', 'quantity': 1.5, 'unit': 'tsp'},
      ],
      'steps': [
        {'id': 's2', 'order': 2, 'instruction': 'Serve'},
        {'id': 's1', 'order': 1, 'instruction': 'Boil'},
      ],
      'averageStars': 4.5,
      'ratingCount': 2,
      'ratings': [
        {
          'id': 'ra1',
          'userId': 'u1',
          'stars': 5,
          'comment': 'Great',
          'createdAt': '2026-12-01T10:00:00+00:00',
          'updatedAt': null,
        },
      ],
      'myRating': {
        'id': 'ra1',
        'userId': 'u1',
        'stars': 5,
        'comment': 'Great',
        'createdAt': '2026-12-01T10:00:00+00:00',
        'updatedAt': null,
      },
      'imageUrl': 'https://picsum.photos/seed/x/800/600',
      'difficultyLevel': 2,
      'recipeType': 1,
      'origin': 1,
      'mealsPerCook': 2,
      'appropriateForMealTypes': [2, 3],
      'seasonality': 0,
      'updatedAt': '2026-12-05T08:30:00.1234567+00:00',
      'version': version,
    };

void main() {
  test('parses a backend RecipeDto', () {
    final dto = RecipeDto.fromJson(recipeJson());
    expect(dto.name, 'Soup');
    expect(dto.ingredients.single.quantity, 1.5);
    expect(dto.steps.map((s) => s.order), [2, 1]);
    expect(dto.myRatingStars, 5);
    expect(dto.appropriateForMealTypes, [2, 3]);
    expect(dto.updatedAt.isUtc, isTrue);
    expect(dto.version, 1);
  });

  test('parses a sync page', () {
    final page = RecipeSyncPage.fromJson({
      'serverTime': '2026-12-06T12:00:00+00:00',
      'items': [recipeJson()],
      'liveIds': ['r1', 'r2'],
    });
    expect(page.serverTime, DateTime.utc(2026, 12, 6, 12));
    expect(page.items.single.id, 'r1');
    expect(page.liveIds, ['r1', 'r2']);
  });
}
