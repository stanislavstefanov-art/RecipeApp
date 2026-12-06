import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_bg.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_en.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_command.dart';
import 'package:recipes_flutter/core/sync/outbox/outbox_descriptions.dart';

OutboxCommand cmd(OutboxType type, Map<String, dynamic> payload, {Map<String, dynamic>? snapshot, String? target}) =>
    OutboxCommand(
      id: 1,
      type: type,
      recipeId: 'r1',
      targetId: target,
      payload: payload,
      idempotencyKey: 'k',
      status: OutboxStatus.conflict,
      errorCode: null,
      errorMessage: null,
      serverSnapshot: snapshot,
      createdAt: DateTime.utc(2026),
      firstSentAt: null,
    );

void main() {
  final en = AppLocalizationsEn();

  group('commandLabel and my value', () {
    test('rename', () {
      final c = cmd(OutboxType.rename, {'name': 'Better soup', 'expectedName': 'Soup'});
      expect(commandLabel(en, c), 'Rename');
      expect(myValueText(en, c), 'Better soup');
    });

    test('enum-like settings use the translated labels', () {
      expect(myValueText(en, cmd(OutboxType.setType, {'value': 2, 'expected': 1})), 'Salad');
      expect(myValueText(en, cmd(OutboxType.setOrigin, {'value': 3, 'expected': 1})), 'Bought');
      expect(myValueText(en, cmd(OutboxType.setSeasonality, {'value': 4, 'expected': 0})), 'Winter');
      expect(myValueText(en, cmd(OutboxType.setDifficulty, {'value': 3, 'expected': 1})), 'Hard');
      expect(myValueText(en, cmd(OutboxType.setDifficulty, {'value': null, 'expected': 1})), 'Not set');
      expect(myValueText(en, cmd(OutboxType.setMealsPerCook, {'value': 2, 'expected': 1})), '2');
      expect(myValueText(en, cmd(OutboxType.setSuitableMealTypes, {'value': [1, 3], 'expected': []})), 'Breakfast, Dinner');
    });

    test('ingredients, steps, moves and ratings', () {
      expect(
        myValueText(en, cmd(OutboxType.updateIngredient, {'name': 'Salt', 'quantity': 1.5, 'unit': 'tsp'})),
        'Salt — 1.5 tsp',
      );
      expect(myValueText(en, cmd(OutboxType.addStep, {'id': 's', 'instruction': 'Boil'})), 'Boil');
      expect(myValueText(en, cmd(OutboxType.moveStep, {'id': 's', 'direction': 'up'})), 'Move up');
      expect(myValueText(en, cmd(OutboxType.rate, {'stars': 3, 'comment': 'ok'})), '★★★ ok');
    });

    test('is translated into Bulgarian', () {
      final bg = AppLocalizationsBg();
      expect(commandLabel(bg, cmd(OutboxType.rename, {})), 'Преименуване');
      expect(myValueText(bg, cmd(OutboxType.setType, {'value': 2, 'expected': 1})), 'Салата');
    });
  });

  group('server value (from the 409 snapshot)', () {
    test('rename shows the server name', () {
      final c = cmd(OutboxType.rename, {'name': 'Mine'}, snapshot: {'name': 'Theirs'});
      expect(serverValueText(en, c), 'Theirs');
    });

    test('type shows the translated server value', () {
      final c = cmd(OutboxType.setType, {'value': 2}, snapshot: {'recipeType': 3});
      expect(serverValueText(en, c), 'Appetizer');
    });

    test('an ingredient shows the server ingredient, or null when it is gone', () {
      final snapshot = {
        'ingredients': [
          {'id': 'i1', 'name': 'Salt', 'quantity': 2.0, 'unit': 'g'},
        ],
      };
      expect(serverValueText(en, cmd(OutboxType.updateIngredient, {}, snapshot: snapshot, target: 'i1')), 'Salt — 2 g');
      expect(serverValueText(en, cmd(OutboxType.updateIngredient, {}, snapshot: snapshot, target: 'other')), isNull);
    });

    test('a step shows the server instruction', () {
      final c = cmd(OutboxType.updateStep, {}, target: 's1', snapshot: {
        'steps': [
          {'id': 's1', 'order': 1, 'instruction': 'Boil gently'},
        ],
      });
      expect(serverValueText(en, c), 'Boil gently');
    });

    test('is null without a snapshot or for commands that never conflict', () {
      expect(serverValueText(en, cmd(OutboxType.rename, {'name': 'x'})), isNull);
      expect(serverValueText(en, cmd(OutboxType.addStep, {}, snapshot: {'steps': []})), isNull);
    });
  });
}
