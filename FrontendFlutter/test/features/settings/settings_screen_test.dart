import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/settings/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_app.dart';

class _FakeSyncController extends SyncController {
  static int manualRuns = 0;

  @override
  Future<SyncStatus> build() async => const SyncStatus(meta: SyncMeta());

  @override
  Future<SyncRunResult> sync({bool manual = false, bool afterEdit = false}) async {
    if (manual) manualRuns++;
    return const SyncRunResult(SyncRunStatus.synced);
  }
}

void main() {
  testWidgets('switching language persists and Sync now runs a manual sync', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    _FakeSyncController.manualRuns = 0;

    await pumpScreen(tester, const SettingsScreen(), overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      syncControllerProvider.overrideWith(_FakeSyncController.new),
    ]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(prefs.getString('settings.language'), 'en');

    final syncNow = find.byKey(const Key('sync-now'));
    await tester.scrollUntilVisible(syncNow, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(syncNow);
    await tester.pumpAndSettle();
    expect(_FakeSyncController.manualRuns, 1);
  });

  testWidgets('"Read each step aloud" is off by default and the choice persists', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await pumpScreen(tester, const SettingsScreen(), overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      syncControllerProvider.overrideWith(_FakeSyncController.new),
    ]);
    await tester.pumpAndSettle();

    final tile = find.byKey(const Key('cooking-read-aloud'));
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);

    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(prefs.getBool('settings.cookingReadAloud'), isTrue);
  });
}
