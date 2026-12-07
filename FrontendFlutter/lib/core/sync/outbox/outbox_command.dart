import 'dart:convert';

import '../../db/app_database.dart';

/// What an offline edit does. Names are stored in the database; do not rename them.
enum OutboxType {
  createRecipe,
  rename,
  setType,
  setOrigin,
  setDifficulty,
  setMealsPerCook,
  setSeasonality,
  setSuitableMealTypes,
  addIngredient,
  updateIngredient,
  addStep,
  updateStep,
  moveStep,
  rate,

  // FL-2.1: deletes. Idempotent on the server (a 404 means it is already gone), so they never conflict.
  deleteRecipe,
  removeIngredient,
  removeStep,
  deleteRating,
}

enum OutboxStatus {
  /// Waiting to be sent.
  pending,

  /// The server answered 409: that field changed there too. Needs the user's choice.
  conflict,

  /// The server refused it (validation, or the recipe/item no longer exists).
  rejected,

  /// Sent once more than 30 days ago and never acknowledged; not retried blindly (the server forgot its key).
  stale,
}

/// What the UI shows for a recipe that has queued edits.
enum RecipeOutboxState { waiting, needsAttention }

class OutboxCounts {
  const OutboxCounts({required this.pending, required this.parked});

  final int pending;
  final int parked;

  bool get isEmpty => pending == 0 && parked == 0;
}

class OutboxCommand {
  const OutboxCommand({
    required this.id,
    required this.type,
    required this.recipeId,
    required this.targetId,
    required this.payload,
    required this.idempotencyKey,
    required this.status,
    required this.errorCode,
    required this.errorMessage,
    required this.serverSnapshot,
    required this.createdAt,
    required this.firstSentAt,
  });

  factory OutboxCommand.fromRow(OutboxRow row) => OutboxCommand(
        id: row.id,
        type: OutboxType.values.byName(row.type),
        recipeId: row.recipeId,
        targetId: row.targetId,
        payload: jsonDecode(row.payload) as Map<String, dynamic>,
        idempotencyKey: row.idempotencyKey,
        status: OutboxStatus.values.byName(row.status),
        errorCode: row.errorCode,
        errorMessage: row.errorMessage,
        serverSnapshot: row.serverSnapshot == null ? null : jsonDecode(row.serverSnapshot!) as Map<String, dynamic>,
        createdAt: row.createdAt.toUtc(),
        firstSentAt: row.firstSentAt?.toUtc(),
      );

  final int id;
  final OutboxType type;
  final String recipeId;
  final String? targetId;
  final Map<String, dynamic> payload;
  final String idempotencyKey;
  final OutboxStatus status;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic>? serverSnapshot;
  final DateTime createdAt;
  final DateTime? firstSentAt;
}
