import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';
import '../../cooking_log/providers/cooking_log_providers.dart';
import '../../expenses/data/expense_repository.dart';
import '../../expenses/providers/expense_providers.dart';
import '../../meal_plans/data/meal_plan_repository.dart';
import '../../meal_plans/providers/meal_plan_providers.dart';
import '../../people/providers/people_providers.dart';
import '../../recipes/providers/recipes_providers.dart';
import '../../shopping/providers/shopping_providers.dart';
import '../logic/home_summary.dart';

/// Tests pin the day.
final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today's meals over all plans. autoDispose, so coming back to the home screen on another day reads that day.
final todayMealsProvider = StreamProvider.autoDispose<List<PlannedMeal>>(
  (ref) => ref.watch(mealPlanRepositoryProvider).watchOn(dayKey(ref.watch(homeClockProvider)())),
);

/// Everything comes from the local database, so a number is 0 until its stream has a value: there is no loading or
/// error state on the home screen.
final homeSummaryProvider = Provider.autoDispose<HomeSummary>((ref) {
  final stats = ref.watch(cookingStatsProvider).value ?? const [];
  final lists = ref.watch(shoppingListsProvider).value ?? const [];
  final expenses = ref.watch(expensesProvider).value ?? const [];
  return HomeSummary(
    recipes: ref.watch(recipeListProvider).value?.length ?? 0,
    plans: ref.watch(mealPlansProvider).value?.length ?? 0,
    toBuy: lists.fold(0, (sum, l) => sum + l.openCount),
    timesCooked: stats.fold(0, (sum, s) => sum + s.timesCooked),
    mostCooked: stats.isEmpty ? null : stats.first.recipeName,
    people: ref.watch(peopleNamesProvider).value?.length ?? 0,
    monthSpend: monthSpend(
      [for (final e in expenses) if (e.state != ExpenseState.refused) e.expense],
      ref.watch(homeClockProvider)(),
    ),
  );
});
