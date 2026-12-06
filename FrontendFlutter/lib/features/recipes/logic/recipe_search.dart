import '../data/recipes_repository.dart';

/// Case-insensitive (Unicode-aware) match on recipe name or any ingredient name.
List<RecipeListItem> filterRecipes(List<RecipeListItem> items, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return items
      .where((i) =>
          i.recipe.name.toLowerCase().contains(q) || i.ingredientNames.any((n) => n.toLowerCase().contains(q)))
      .toList();
}
