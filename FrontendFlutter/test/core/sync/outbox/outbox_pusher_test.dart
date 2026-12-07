import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/api/api_exceptions.dart';
import 'package:recipes_flutter/core/db/app_database.dart';
import 'package:recipes_flutter/core/sync/outbox/http_outbox_sender.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_pusher.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_repository.dart';

class FakeSender implements OutboxSender {
  final List<int> sentIds = [];
  final Map<int, Object> failures = {};
  Map<String, dynamic>? snapshot = {'name': 'Theirs'};
  bool snapshotFails = false;

  @override
  Future<void> send(OutboxCommand command) async {
    sentIds.add(command.id);
    final failure = failures[command.id];
    if (failure != null) throw failure;
  }

  @override
  Future<Map<String, dynamic>?> fetchRecipe(String recipeId) async {
    if (snapshotFails) throw const NetworkException();
    return snapshot;
  }
}

void main() {
  late AppDatabase db;
  late OutboxRepository outbox;
  late FakeSender sender;
  late OutboxPusher pusher;
  var now = DateTime.utc(2026, 12, 6, 12);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 12, 6, 12);
    outbox = OutboxRepository(db, clock: () => now);
    sender = FakeSender();
    pusher = OutboxPusher(outbox, sender, clock: () => now);
  });
  tearDown(() => db.close());

  Future<int> add(String recipe, {OutboxType type = OutboxType.rename}) =>
      outbox.enqueue(type: type, recipeId: recipe, payload: {'name': 'x'});

  Future<OutboxCommand> byId(int id) async => (await outbox.all()).firstWhere((c) => c.id == id);

  test('sends pending commands in order and deletes them once the server accepted them', () async {
    final a = await add('r1');
    final b = await add('r2');

    final result = await pusher.push();

    expect(sender.sentIds, [a, b]);
    expect(await outbox.all(), isEmpty);
    expect(result.sent, 2);
    expect(result.drainedRecipeIds, {'r1', 'r2'});
  });

  test('records the first send time before sending', () async {
    final id = await add('r1');
    sender.failures[id] = const NetworkException();

    await expectLater(pusher.push(), throwsA(isA<NetworkException>()));

    expect((await byId(id)).firstSentAt, now);
    expect((await byId(id)).status, OutboxStatus.pending);
  });

  test('a conflict is parked with the server snapshot and blocks only that recipe', () async {
    final a = await add('r1');
    final later = await add('r1', type: OutboxType.setType);
    final other = await add('r2');
    sender.failures[a] = const ApiProblemException(statusCode: 409, code: 'Recipe.Conflict', detail: 'changed');

    final result = await pusher.push();

    final parked = await byId(a);
    expect(parked.status, OutboxStatus.conflict);
    expect(parked.errorCode, 'Recipe.Conflict');
    expect(parked.serverSnapshot, {'name': 'Theirs'});
    expect(sender.sentIds, [a, other]);
    expect((await byId(later)).status, OutboxStatus.pending);
    expect(result.conflicts, 1);
    expect(result.drainedRecipeIds, {'r2'});
  });

  test('a conflict is still parked when the snapshot cannot be fetched', () async {
    final a = await add('r1');
    sender.failures[a] = const ApiProblemException(statusCode: 409, code: 'Recipe.Conflict');
    sender.snapshotFails = true;

    await pusher.push();

    final parked = await byId(a);
    expect(parked.status, OutboxStatus.conflict);
    expect(parked.serverSnapshot, isNull);
  });

  test('a 409 that is not a field conflict (id already in use) is rejected', () async {
    final a = await add('r1');
    sender.failures[a] = const ApiProblemException(statusCode: 409, code: 'Ingredient.IdInUse', detail: 'in use');

    await pusher.push();

    expect((await byId(a)).status, OutboxStatus.rejected);
  });

  test('404 and validation errors are rejected with the server message', () async {
    final notFound = await add('r1');
    final invalid = await add('r2');
    sender.failures[notFound] = const ApiProblemException(statusCode: 404, code: 'Recipe.NotFound', detail: 'gone');
    sender.failures[invalid] = const ApiProblemException(statusCode: 400, validationErrors: {
      'Name': ['Name is too long'],
    });

    final result = await pusher.push();

    final a = await byId(notFound);
    expect([a.status, a.errorCode, a.errorMessage], [OutboxStatus.rejected, 'Recipe.NotFound', 'gone']);
    final b = await byId(invalid);
    expect([b.status, b.errorMessage], [OutboxStatus.rejected, 'Name is too long']);
    expect(result.rejected, 2);
  });

  test('a rejected command blocks later commands for the same recipe', () async {
    final a = await add('r1');
    await add('r1', type: OutboxType.setType);
    sender.failures[a] = const ApiProblemException(statusCode: 400, detail: 'bad');

    await pusher.push();

    expect(sender.sentIds, [a]);
  });

  test('parked commands from an earlier run keep blocking their recipe', () async {
    final a = await add('r1');
    await outbox.park(a, OutboxStatus.conflict, errorMessage: 'x');
    await add('r1', type: OutboxType.setType);
    final free = await add('r2');

    await pusher.push();

    expect(sender.sentIds, [free]);
  });

  test('401, network, 503 and 500 stop the push and leave the command pending', () async {
    for (final failure in <Object>[
      const UnauthorizedException(),
      const NetworkException(),
      const ServerUnavailableException(retryAfter: Duration(seconds: 30)),
      const ApiProblemException(statusCode: 500, detail: 'boom'),
    ]) {
      final id = await add('r-${failure.runtimeType}');
      sender.failures[id] = failure;

      await expectLater(pusher.push(), throwsA(predicate((e) => e.runtimeType == failure.runtimeType)));

      expect((await byId(id)).status, OutboxStatus.pending, reason: '${failure.runtimeType}');
      await outbox.delete(id);
    }
  });

  test('earlier successes are kept when a later command hits a network error', () async {
    final a = await add('r1');
    final b = await add('r2');
    sender.failures[b] = const NetworkException();

    await expectLater(pusher.push(), throwsA(isA<NetworkException>()));

    expect((await outbox.all()).map((c) => c.id), [b]);
    expect(sender.sentIds, [a, b]);
  });

  test('a command first sent more than 30 days ago is parked as stale, never retried blindly', () async {
    final id = await add('r1');
    await outbox.markSent(id);
    now = now.add(const Duration(days: 31));

    final result = await pusher.push();

    expect(sender.sentIds, isEmpty);
    expect((await byId(id)).status, OutboxStatus.stale);
    expect(result.rejected, 1);
  });

  test('a 404 on a delete means it is already gone: the command is dropped, not parked', () async {
    final recipe = await add('r1', type: OutboxType.deleteRecipe);
    final ingredient = await add('r2', type: OutboxType.removeIngredient);
    final rating = await add('r3', type: OutboxType.deleteRating);
    sender.failures
      ..[recipe] = const ApiProblemException(statusCode: 404)
      ..[ingredient] = const ApiProblemException(statusCode: 404)
      ..[rating] = const ApiProblemException(statusCode: 404);

    final result = await pusher.push();

    expect(await outbox.all(), isEmpty);
    expect(result.rejected, 0);
    expect(result.drainedRecipeIds, {'r1', 'r2', 'r3'});
  });

  test('a 404 on an edit that is not a delete is still a refusal', () async {
    final id = await add('r1');
    sender.failures[id] = const ApiProblemException(statusCode: 404, detail: 'gone');

    final result = await pusher.push();

    expect(result.rejected, 1);
    expect((await byId(id)).status, OutboxStatus.rejected);
  });

  test('a recipe that still has commands is not reported as drained', () async {
    final a = await add('r1');
    await add('r1', type: OutboxType.setType);
    sender.failures[a] = const ApiProblemException(statusCode: 400, detail: 'bad');
    final ok = await add('r2');

    final result = await pusher.push();

    expect(sender.sentIds, [a, ok]);
    expect(result.drainedRecipeIds, {'r2'});
  });
}
