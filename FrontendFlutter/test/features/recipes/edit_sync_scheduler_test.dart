import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/features/recipes/providers/recipe_edit_providers.dart';

void main() {
  test('runs once, two quiet minutes after the last edit', () {
    fakeAsync((async) {
      var runs = 0;
      final scheduler = EditSyncScheduler(() async {
        runs++;
        return null;
      });

      scheduler.noteEdit();
      async.elapse(const Duration(seconds: 90));
      scheduler.noteEdit(); // restarts the quiet period
      async.elapse(const Duration(seconds: 90));
      expect(runs, 0);

      async.elapse(const Duration(seconds: 31));
      expect(runs, 1);

      async.elapse(const Duration(minutes: 10));
      expect(runs, 1);
      scheduler.dispose();
    });
  });

  test('dispose cancels a pending run', () {
    fakeAsync((async) {
      var runs = 0;
      final scheduler = EditSyncScheduler(() async {
        runs++;
        return null;
      });

      scheduler.noteEdit();
      scheduler.dispose();
      async.elapse(const Duration(minutes: 5));

      expect(runs, 0);
    });
  });
}
