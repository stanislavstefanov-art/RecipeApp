import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';
import '../data/recipes_repository.dart';

final recipesRepositoryProvider = Provider<RecipesRepository>((ref) => RecipesRepository(ref.watch(databaseProvider)));

final recipeListProvider =
    StreamProvider<List<RecipeListItem>>((ref) => ref.watch(recipesRepositoryProvider).watchAll());

final recipeDetailProvider = StreamProvider.family<RecipeDetail?, String>(
  (ref, id) => ref.watch(recipesRepositoryProvider).watchDetail(id),
);
