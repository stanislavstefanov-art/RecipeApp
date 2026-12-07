import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_providers.dart';
import '../api/list_fill_api.dart';

import '../../../core/sync/sync_providers.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../data/shopping_outbox.dart';
import '../data/shopping_repository.dart';

final shoppingListsProvider =
    StreamProvider<List<ShoppingListSummary>>((ref) => ref.watch(shoppingRepositoryProvider).watchLists());

final shoppingDetailProvider = StreamProvider.family<ShoppingListDetail?, String>(
  (ref, id) => ref.watch(shoppingRepositoryProvider).watchDetail(id),
);

final shoppingRejectedProvider =
    StreamProvider<List<ShoppingCommand>>((ref) => ref.watch(shoppingOutboxProvider).watchRejected());

final shoppingPendingCountProvider =
    StreamProvider<int>((ref) => ref.watch(shoppingOutboxProvider).watchPendingCount());

/// The household a new list goes to: the one most lists use, else the one most recipes use.
final shoppingHouseholdProvider = Provider<Future<String?> Function()>((ref) {
  final shopping = ref.watch(shoppingRepositoryProvider);
  final editor = ref.watch(recipeEditorProvider);
  return () async => await shopping.defaultHouseholdId() ?? await editor.defaultHouseholdId();
});

final listFillApiProvider = Provider<ListFillApi>((ref) => HttpListFillApi(ref.watch(apiClientProvider)));
