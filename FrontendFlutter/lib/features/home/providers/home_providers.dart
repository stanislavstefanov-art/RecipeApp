import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../meal_plans/data/meal_plan_repository.dart';
import '../../../core/sync/sync_providers.dart';

/// Tests pin the day.
final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// `yyyy-MM-dd`, the way plans store a day.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Today's meals over all plans, from the local database. autoDispose, so coming back to the home screen on another
/// day reads that day.
final todayMealsProvider = StreamProvider.autoDispose<List<PlannedMeal>>(
  (ref) => ref.watch(mealPlanRepositoryProvider).watchOn(dayKey(ref.watch(homeClockProvider)())),
);
