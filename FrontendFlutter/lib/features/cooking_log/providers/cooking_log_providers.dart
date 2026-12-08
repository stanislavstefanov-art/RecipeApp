import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';
import '../data/cooking_log_repository.dart';
import '../data/lifestylebuddy_export.dart';

final cookingHistoryProvider = StreamProvider.family<List<HistoryItem>, String>(
  (ref, recipeId) => ref.watch(cookingLogRepositoryProvider).watchForRecipe(recipeId),
);

final cookingStatsProvider = StreamProvider<List<CookingStat>>(
  (ref) => ref.watch(cookingLogRepositoryProvider).watchStats(),
);

final fileSharerProvider = Provider<FileSharer>((ref) => const PlatformFileSharer());

final lifeStyleBuddyExportProvider = Provider<LifeStyleBuddyExport>(
  (ref) => LifeStyleBuddyExport(ref.watch(cookingLogApiProvider), ref.watch(fileSharerProvider)),
);
