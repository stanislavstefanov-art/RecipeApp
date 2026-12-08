import '../data/recipes_repository.dart';

/// Whether a recipe was typed in or made by the import.
enum RecipeSource { all, manual, imported }

/// The list filters of the web app. `null` (or [RecipeSource.all]) means "any".
class RecipeFilter {
  const RecipeFilter({this.type, this.source = RecipeSource.all, this.origin, this.minStars});

  /// A `RecipeType` int (1 main dish, 2 salad, 3 appetizer).
  final int? type;
  final RecipeSource source;

  /// A `RecipeOrigin` int (1 home, 2 borrowed, 3 bought).
  final int? origin;

  /// 1 to 5: only recipes rated at least this on average (unrated ones are left out).
  final int? minStars;

  /// How many of the four are set.
  int get activeCount => [type != null, source != RecipeSource.all, origin != null, minStars != null].where((b) => b).length;

  bool get isActive => activeCount > 0;

  bool matches(RecipeListItem item) {
    final r = item.recipe;
    if (type != null && r.recipeType != type) return false;
    if (source == RecipeSource.manual && r.isImported) return false;
    if (source == RecipeSource.imported && !r.isImported) return false;
    if (origin != null && r.origin != origin) return false;
    if (minStars != null && (r.averageStars == null || r.averageStars! < minStars!)) return false;
    return true;
  }
}

/// Case-insensitive (Unicode-aware) match on recipe name or any ingredient name, narrowed by the [filter].
List<RecipeListItem> filterRecipes(List<RecipeListItem> items, String query, {RecipeFilter filter = const RecipeFilter()}) {
  final q = query.trim().toLowerCase();
  return items
      .where(filter.matches)
      .where((i) =>
          q.isEmpty || i.recipe.name.toLowerCase().contains(q) || i.ingredientNames.any((n) => n.toLowerCase().contains(q)))
      .toList();
}
