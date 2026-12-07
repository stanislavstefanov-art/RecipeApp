import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../data/recipe_editor.dart';
import '../data/recipe_images.dart';

final imagePickerProvider = Provider<ImagePickerPort>((ref) => PlatformImagePicker());

final recipeImageServiceProvider =
    Provider<RecipeImageService>((ref) => HttpRecipeImageService(ref.watch(apiClientProvider)));

final recipeEditorProvider =Provider<RecipeEditor>((ref) {
  final userId = ref.watch(sessionProvider.select((s) => s?.userId));
  if (userId == null) throw StateError('No signed-in user');
  return RecipeEditor(ref.watch(databaseProvider), ref.watch(outboxRepositoryProvider), userId: userId);
});

/// After an edit, waits two quiet minutes and then lets the sync engine push — which it only does when the
/// server was reached in the last 45 minutes (the free database is probably still awake). Foreground only: no
/// background timers, ever.
final editSyncSchedulerProvider = Provider<EditSyncScheduler>((ref) {
  final scheduler = EditSyncScheduler(() => ref.read(syncControllerProvider.notifier).sync(afterEdit: true));
  ref.onDispose(scheduler.dispose);
  return scheduler;
});

class EditSyncScheduler {
  EditSyncScheduler(this._run, {this.delay = const Duration(minutes: 2)});

  final Future<Object?> Function() _run;
  final Duration delay;
  Timer? _timer;

  /// Call after every edit; each call restarts the quiet period.
  void noteEdit() {
    _timer?.cancel();
    _timer = Timer(delay, () {
      unawaited(_run());
    });
  }

  void dispose() => _timer?.cancel();
}
