import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/cooking_log/screens/cooking_stats_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/conflicts/screens/conflicts_screen.dart';
import '../../features/cooking/screens/cooking_screen.dart';
import '../../features/expenses/screens/expenses_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/meal_plans/screens/meal_plan_screen.dart';
import '../../features/meal_plans/screens/meal_plans_screen.dart';
import '../../features/people/screens/people_screen.dart';
import '../../features/ai/screens/import_recipe_screen.dart';
import '../../features/ai/screens/suggest_plan_screen.dart';
import '../../features/recipes/screens/new_recipe_screen.dart';
import '../../features/recipes/screens/recipe_detail_screen.dart';
import '../../features/recipes/screens/recipe_list_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/shopping/screens/shopping_list_screen.dart';
import '../../features/shopping/screens/shopping_lists_screen.dart';
import '../../features/units/screens/units_screen.dart';
import '../auth/auth_providers.dart';
import '../sync/sync_lifecycle_trigger.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final signedIn = ValueNotifier<bool>(ref.read(sessionProvider) != null);
  ref.listen(sessionProvider, (_, next) => signedIn.value = next != null);
  ref.onDispose(signedIn.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: signedIn,
    redirect: (context, state) {
      final atAuth = state.matchedLocation == '/login' || state.matchedLocation == '/register';
      if (!signedIn.value) return atAuth ? null : '/login';
      return atAuth ? '/' : null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      ShellRoute(
        builder: (_, _, child) => SyncLifecycleTrigger(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const HomeScreen(),
            routes: [
              GoRoute(
                path: 'recipes',
                builder: (_, _) => const RecipeListScreen(),
                routes: [
                  GoRoute(path: 'new', builder: (_, _) => const NewRecipeScreen()),
                  GoRoute(path: 'import', builder: (_, _) => const ImportRecipeScreen()),
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => RecipeDetailScreen(recipeId: state.pathParameters['id']!),
                    routes: [
                      GoRoute(path: 'cook', builder: (_, state) => CookingScreen(recipeId: state.pathParameters['id']!)),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: 'plans',
                builder: (_, _) => const MealPlansScreen(),
                routes: [
                  GoRoute(path: 'suggest', builder: (_, _) => const SuggestPlanScreen()),
                  GoRoute(path: ':id', builder: (_, state) => MealPlanScreen(planId: state.pathParameters['id']!)),
                ],
              ),
              GoRoute(
                path: 'shopping',
                builder: (_, _) => const ShoppingListsScreen(),
                routes: [
                  GoRoute(path: ':id', builder: (_, state) => ShoppingListScreen(listId: state.pathParameters['id']!)),
                ],
              ),
              GoRoute(path: 'expenses', builder: (_, _) => const ExpensesScreen()),
              GoRoute(path: 'people', builder: (_, _) => const PeopleScreen()),
              GoRoute(path: 'cooking-stats', builder: (_, _) => const CookingStatsScreen()),
              GoRoute(path: 'units', builder: (_, _) => const UnitsScreen()),
              GoRoute(path: 'conflicts', builder: (_, _) => const ConflictsScreen()),
              GoRoute(path: 'settings', builder: (_, _) => const SettingsScreen()),
            ],
          ),
        ],
      ),
    ],
  );
});
