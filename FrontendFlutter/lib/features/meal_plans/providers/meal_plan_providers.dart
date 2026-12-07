import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';
import '../data/meal_plan_outbox.dart';
import '../data/meal_plan_repository.dart';

final mealPlansProvider =
    StreamProvider<List<MealPlanSummary>>((ref) => ref.watch(mealPlanRepositoryProvider).watchPlans());

final mealPlanDetailProvider = StreamProvider.family<MealPlanDetail?, String>(
  (ref, id) => ref.watch(mealPlanRepositoryProvider).watchDetail(id),
);

final mealPlanRejectedProvider =
    StreamProvider<List<MealPlanCommand>>((ref) => ref.watch(mealPlanOutboxProvider).watchRejected());
