import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/auth/auth_providers.dart';
import 'package:recipes_flutter/core/auth/session.dart';
import 'package:recipes_flutter/core/settings/settings_providers.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/sync_engine.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_providers.dart';
import 'package:recipes_flutter/features/settings/api/user_data_api.dart';
import 'package:recipes_flutter/features/settings/providers/settings_api_providers.dart';
import 'package:recipes_flutter/features/settings/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_app.dart';

class _MockClient extends Mock implements ApiClient {}

class _FakeUserDataApi implements UserDataApi {
  int clears = 0;
  Object? failWith;

  @override
  Future<void> clearAll() async {
    if (failWith != null) throw failWith!;
    clears++;
  }
}

class _RecordingSync extends SyncController {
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
  test('clear all goes to the route the web app uses', () async {
    final client = _MockClient();
    when(() => client.deleteJson(any())).thenAnswer((_) async => null);

    await HttpUserDataApi(client).clearAll();

    verify(() => client.deleteJson('/api/user/data')).called(1);
  });

  group('screen', () {
    late _FakeUserDataApi api;

    setUp(() {
      api = _FakeUserDataApi();
      _RecordingSync.manualRuns = 0;
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await pumpScreen(tester, const SettingsScreen(), overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        syncControllerProvider.overrideWith(_RecordingSync.new),
        userDataApiProvider.overrideWithValue(api),
        outboxCountsProvider.overrideWith((ref) => Stream.value(const OutboxCounts(pending: 0, parked: 0))),
        initialSessionProvider.overrideWithValue(Session(
          token: 't',
          expiresAt: DateTime.utc(2099),
          userId: 'u1',
          email: 'elena@example.com',
          displayName: 'Elena Petrova',
        )),
      ]);
      await tester.pumpAndSettle();
    }

    testWidgets('shows who is signed in', (tester) async {
      await open(tester);

      final tile = find.byKey(const Key('account-tile'));
      expect(find.descendant(of: tile, matching: find.text('Elena Petrova')), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text('elena@example.com')), findsOneWidget);
    });

    testWidgets('clear all asks first with the warning; confirming deletes, then syncs', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('clear-data')));
      await tester.pumpAndSettle();
      expect(find.textContaining('This cannot be undone'), findsOneWidget);
      expect(api.clears, 0);
      await tester.tap(find.byKey(const Key('clear-data-confirm')));
      await tester.pumpAndSettle();

      expect(api.clears, 1);
      expect(_RecordingSync.manualRuns, 1);
      expect(find.text('All your data was deleted.'), findsOneWidget);
    });

    testWidgets('cancelling deletes nothing', (tester) async {
      await open(tester);

      await tester.tap(find.byKey(const Key('clear-data')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(api.clears, 0);
      expect(_RecordingSync.manualRuns, 0);
    });

    testWidgets('offline: one plain line, nothing deleted and no sync', (tester) async {
      api.failWith = const NetworkException();
      await open(tester);

      await tester.tap(find.byKey(const Key('clear-data')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('clear-data-confirm')));
      await tester.pumpAndSettle();

      expect(api.clears, 0);
      expect(_RecordingSync.manualRuns, 0);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('All your data was deleted.'), findsNothing);
    });
  });
}
