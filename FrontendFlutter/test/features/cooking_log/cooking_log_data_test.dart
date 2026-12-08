import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/features/cooking_log/api/cooking_log_api.dart';
import 'package:recipes_flutter/features/cooking_log/api/cooking_log_dto.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_outbox.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_repository.dart';
import 'package:recipes_flutter/features/cooking_log/data/cooking_log_sync_resource.dart';
import 'package:recipes_flutter/features/recipes/data/recipes_repository.dart';

class _NoApi extends CookingLogApi {
  _NoApi() : super(ApiClient(baseUrl: 'http://unused', tokenProvider: () async => null));
}

class FakeSender implements CookingLogSender {
  final List<int> sentIds = [];
  final Map<int, Object> failures = {};

  @override
  Future<void> send(CookingLogCommand command) async {
    sentIds.add(command.id);
    final failure = failures[command.id];
    if (failure != null) throw failure;
  }
}

CookingLogEntryDto serverEntry(String id, {String recipe = 'r1', String on = '2026-12-01'}) => CookingLogEntryDto(
      id: id,
      recipeId: recipe,
      recipeName: 'Soup',
      cookedOn: on,
      servings: 2,
      createdAt: DateTime.utc(2026, 12, 1, 18),
    );

void main() {
  late AppDatabase db;
  late CookingLogOutbox outbox;
  late CookingLogRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    outbox = CookingLogOutbox(db);
    repo = CookingLogRepository(db, outbox);
  });
  tearDown(() => db.close());

  Future<List<HistoryItem>> history([String recipe = 'r1']) => repo.watchForRecipe(recipe).first;

  group('repository', () {
    test('log shows the entry at once as waiting and queues it with the same id', () async {
      final id = await repo.log(
        recipeId: 'r1',
        recipeName: 'Soup',
        cookedOn: DateTime(2026, 12, 7),
        servings: 3,
        notes: '  tasty ',
      );

      final item = (await history()).single;
      expect(item.entry.id, id);
      expect(item.entry.cookedOn, '2026-12-07');
      expect(item.entry.notes, 'tasty');
      expect(item.state, HistoryState.waiting);
      final queued = (await outbox.all()).single;
      expect(queued.type, CookingLogCommandType.logEntry);
      expect(queued.entryId, id);
      expect(queued.payload, {
        'recipeId': 'r1',
        'cookedOn': '2026-12-07',
        'servings': 3,
        'notes': 'tasty',
        'preparedByPersonIds': null,
      });
    });

    test('blank notes are stored as none', () async {
      await repo.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2, notes: '   ');

      expect((await history()).single.entry.notes, isNull);
    });

    test('history is newest first, per recipe, and entries without a queue are synced', () async {
      await repo.applyPull(upserts: [
        serverEntry('a', on: '2026-11-01'),
        serverEntry('b', on: '2026-12-01'),
        serverEntry('c', recipe: 'other'),
      ], removeIds: {});

      final items = await history();

      expect(items.map((i) => i.entry.id), ['b', 'a']);
      expect(items.map((i) => i.state), everyElement(HistoryState.synced));
    });

    test('deleting an entry the server knows queues a delete; one logged offline is simply forgotten', () async {
      await repo.applyPull(upserts: [serverEntry('known')], removeIds: {});
      final offline = await repo.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2);

      await repo.deleteEntry('known');
      await repo.deleteEntry(offline);

      expect((await history()), isEmpty);
      final queued = await outbox.all();
      expect(queued.map((c) => c.type), [CookingLogCommandType.deleteEntry]);
      expect(queued.single.entryId, 'known');
    });

    test('dismissing a refused log removes the entry; dismissing a refused delete keeps it', () async {
      final id = await repo.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2);
      await outbox.reject((await outbox.all()).single.id, 'Recipe not found');
      expect((await history()).single.state, HistoryState.refused);

      await repo.dismiss((await history()).single.command!);
      expect(await history(), isEmpty);
      expect(await outbox.all(), isEmpty);
      expect(id, isNotEmpty);

      await repo.applyPull(upserts: [serverEntry('known')], removeIds: {});
      await repo.deleteEntry('known');
      await outbox.reject((await outbox.all()).single.id, 'nope');
      // A refused delete: the entry is gone locally but the server still has it; dismiss just clears the queue.
      final refused = (await outbox.all()).single;
      await repo.dismiss(refused);
      expect(await outbox.all(), isEmpty);
    });

    test('the history stream refreshes on log, delete and queue changes', () async {
      await repo.applyPull(upserts: [serverEntry('known')], removeIds: {});
      final seen = <List<String>>[];
      final sub = repo.watchForRecipe('r1').listen((items) => seen.add([for (final i in items) '${i.entry.id}:${i.state.name}']));
      Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 60));
      await tick();
      expect(seen.last, ['known:synced']);

      await repo.deleteEntry('known');
      await tick();
      expect(seen.last, isEmpty);

      final id = await repo.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2);
      await tick();
      expect(seen.last, ['$id:waiting']);

      await outbox.reject((await outbox.all()).last.id, 'no');
      await tick();
      expect(seen.last, ['$id:refused']);
      await sub.cancel();
    });

    test('streams of different features on one database do not shadow each other', () async {
      // drift shares a watch stream between identical SQL: with the recipe stream alive first, the history stream
      // used to stop reacting to cooking-log changes.
      final recipes = RecipesRepository(db);
      final recipeSub = recipes.watchAll().listen((_) {});
      final detailSub = recipes.watchDetail('r1').listen((_) {});
      final seen = <int>[];
      final sub = repo.watchForRecipe('r1').listen((items) => seen.add(items.length));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      await repo.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(seen.last, 1);
      await sub.cancel();
      await recipeSub.cancel();
      await detailSub.cancel();
    });

    test('a pull replaces what changed and removes what the server no longer has', () async {
      await repo.applyPull(upserts: [serverEntry('a'), serverEntry('b')], removeIds: {});

      await repo.applyPull(upserts: [], removeIds: {'a'});

      expect(await repo.allIds(), {'b'});
    });
  });

  group('pusher', () {
    late FakeSender sender;
    late CookingLogPusher pusher;

    setUp(() {
      sender = FakeSender();
      pusher = CookingLogPusher(outbox, sender);
    });

    Future<int> queue(String entry, CookingLogCommandType type) async {
      await outbox.enqueue(type: type, entryId: entry, payload: const {});
      return (await outbox.all()).last.id;
    }

    test('accepted commands are removed in order', () async {
      final a = await queue('e1', CookingLogCommandType.logEntry);
      final b = await queue('e2', CookingLogCommandType.deleteEntry);

      final result = await pusher.push();

      expect(sender.sentIds, [a, b]);
      expect(result.sent, 2);
      expect(await outbox.all(), isEmpty);
    });

    test('a 404 on a delete means it is already gone', () async {
      final id = await queue('e1', CookingLogCommandType.deleteEntry);
      sender.failures[id] = const ApiProblemException(statusCode: 404);

      final result = await pusher.push();

      expect(result.rejected, 0);
      expect(await outbox.all(), isEmpty);
    });

    test('a refused log is parked with the reason and blocks only its own entry', () async {
      final bad = await queue('e1', CookingLogCommandType.logEntry);
      final other = await queue('e2', CookingLogCommandType.logEntry);
      sender.failures[bad] = const ApiProblemException(statusCode: 404, detail: 'Recipe not found');

      final result = await pusher.push();

      expect(result.rejected, 1);
      expect(sender.sentIds, [bad, other]);
      final remaining = await outbox.all();
      expect(remaining.single.status, CookingLogCommandStatus.rejected);
      expect(remaining.single.errorMessage, 'Recipe not found');
    });

    test('offline and server errors leave the command queued and are rethrown', () async {
      final id = await queue('e1', CookingLogCommandType.logEntry);
      sender.failures[id] = const NetworkException();
      await expectLater(pusher.push(), throwsA(isA<NetworkException>()));
      sender.failures[id] = const ApiProblemException(statusCode: 503);
      await expectLater(pusher.push(), throwsA(isA<ApiProblemException>()));

      expect((await outbox.pending()).single.id, id);
    });
  });

  group('sync resource', () {
    late CookingLogSyncResource resource;

    setUp(() => resource = CookingLogSyncResource(_NoApi(), repo, outbox));

    PullBatch batch(List<CookingLogEntryDto> items) => PullBatch(
          serverTime: DateTime.utc(2026, 12, 7),
          itemIds: [for (final i in items) i.id],
          liveIds: [for (final i in items) i.id],
          payload: items,
        );

    test('an entry logged offline is not offered as "deleted on the server"', () async {
      await repo.applyPull(upserts: [serverEntry('server')], removeIds: {});
      final offline = await repo.log(recipeId: 'r1', recipeName: 'Soup', cookedOn: DateTime(2026, 12, 7), servings: 2);

      final local = await resource.localIds();

      expect(local, {'server'});
      expect(local, isNot(contains(offline)));
    });

    test('an entry with a queued delete is not brought back by a pull', () async {
      await repo.applyPull(upserts: [serverEntry('known')], removeIds: {});
      await repo.deleteEntry('known');

      await resource.commit(batches: [batch([serverEntry('known')])], removeIds: {});

      expect(await repo.allIds(), isEmpty);
    });

    test('entries without queued commands are applied and removed as the server says', () async {
      await repo.applyPull(upserts: [serverEntry('a'), serverEntry('gone')], removeIds: {});

      await resource.commit(batches: [batch([serverEntry('a', on: '2026-12-05'), serverEntry('new')])], removeIds: {'gone'});

      expect(await repo.allIds(), {'a', 'new'});
    });
  });
}
