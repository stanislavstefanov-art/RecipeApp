import '../../api/api_exceptions.dart';
import 'http_outbox_sender.dart';
import 'outbox_command.dart';
import 'outbox_repository.dart';

class PushResult {
  const PushResult({
    this.sent = 0,
    this.conflicts = 0,
    this.rejected = 0,
    this.drainedRecipeIds = const {},
    this.drainedListIds = const {},
  });

  /// Commands the server accepted.
  final int sent;

  /// Commands parked because the same field changed on the server too.
  final int conflicts;

  /// Commands parked because the server refused them (or they went stale).
  final int rejected;

  /// Recipes that had at least one command accepted and have nothing left in the queue. The pull must refresh
  /// these explicitly: the pull skipped them while they had queued edits.
  final Set<String> drainedRecipeIds;

  /// The same for shopping lists (their own queue, see `ShoppingPusher`).
  final Set<String> drainedListIds;

  int get parked => conflicts + rejected;
}

/// Replays the outbox against the server. Nothing is ever dropped silently: a command that cannot be applied is
/// parked with the reason, and blocks later commands for the same recipe until the user resolves it.
///
/// Failures that mean "try again later" (no network, 401, 502/503/504, 5xx) are rethrown to the sync engine,
/// leaving the command pending; commands already accepted stay deleted.
class OutboxPusher {
  OutboxPusher(this._outbox, this._sender, {DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  /// The server forgets idempotency keys after 30 days; older unacknowledged commands are not re-sent blindly.
  static const staleAfter = Duration(days: 30);

  static const _deletes = {
    OutboxType.deleteRecipe,
    OutboxType.removeIngredient,
    OutboxType.removeStep,
    OutboxType.deleteRating,
  };

  final OutboxRepository _outbox;
  final OutboxSender _sender;
  final DateTime Function() _clock;

  Future<PushResult> push() async {
    final blocked = <String>{
      for (final c in await _outbox.all())
        if (c.status != OutboxStatus.pending) c.recipeId,
    };
    final succeeded = <String>{};
    var sent = 0;
    var conflicts = 0;
    var rejected = 0;

    for (final command in await _outbox.pending()) {
      if (blocked.contains(command.recipeId)) continue;

      final firstSent = command.firstSentAt;
      if (firstSent != null && _clock().difference(firstSent) > staleAfter) {
        await _outbox.park(
          command.id,
          OutboxStatus.stale,
          errorCode: 'Stale',
          errorMessage: 'This change was sent more than 30 days ago and never confirmed.',
        );
        blocked.add(command.recipeId);
        rejected++;
        continue;
      }

      await _outbox.markSent(command.id);
      try {
        await _sender.send(command);
        await _outbox.delete(command.id);
        succeeded.add(command.recipeId);
        sent++;
      } on ApiProblemException catch (e) {
        if (e.statusCode >= 500) rethrow;
        if (e.statusCode == 404 && _deletes.contains(command.type)) {
          // Already gone (someone else deleted it): the command did its job.
          await _outbox.delete(command.id);
          succeeded.add(command.recipeId);
          continue;
        }
        blocked.add(command.recipeId);
        if (e.statusCode == 409 && e.code == 'Recipe.Conflict') {
          await _outbox.park(
            command.id,
            OutboxStatus.conflict,
            errorCode: e.code,
            errorMessage: e.detail,
            snapshot: await _snapshot(command.recipeId),
          );
          conflicts++;
        } else {
          await _outbox.park(
            command.id,
            OutboxStatus.rejected,
            errorCode: e.code,
            errorMessage: _message(e),
          );
          rejected++;
        }
      }
    }

    final remaining = await _outbox.recipeIdsWithCommands();
    return PushResult(
      sent: sent,
      conflicts: conflicts,
      rejected: rejected,
      drainedRecipeIds: succeeded.difference(remaining),
    );
  }

  Future<Map<String, dynamic>?> _snapshot(String recipeId) async {
    try {
      return await _sender.fetchRecipe(recipeId);
    } on Object {
      return null; // The conflict is real either way; the screen falls back to a plain message.
    }
  }

  static String? _message(ApiProblemException e) =>
      e.validationErrors.isNotEmpty ? e.validationErrors.values.first.first : e.detail;
}
