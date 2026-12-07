import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import 'outbox_command.dart';

/// "Rename", "Type", "Add ingredient"… — what kind of edit this is.
String commandLabel(AppLocalizations l10n, OutboxCommand c) => l10n.commandLabel(c.type.name);

/// The value the user chose, as text.
String myValueText(AppLocalizations l10n, OutboxCommand c) {
  final p = c.payload;
  switch (c.type) {
    case OutboxType.createRecipe || OutboxType.rename:
      return p['name'] as String;
    case OutboxType.setType:
      return l10n.enumsRecipeType('v${p['value']}');
    case OutboxType.setOrigin:
      return l10n.enumsRecipeOrigin('v${p['value']}');
    case OutboxType.setSeasonality:
      return l10n.enumsSeason('v${p['value']}');
    case OutboxType.setDifficulty:
      final level = p['value'];
      return level == null ? l10n.commonNotSet : l10n.enumsDifficulty('v$level');
    case OutboxType.setMealsPerCook:
      return '${p['value']}';
    case OutboxType.setSuitableMealTypes:
      return _mealTypes(l10n, [for (final m in p['value'] as List) m as int]);
    case OutboxType.addIngredient || OutboxType.updateIngredient:
      return _ingredient(p['name'] as String, (p['quantity'] as num).toDouble(), p['unit'] as String? ?? '');
    case OutboxType.addStep || OutboxType.updateStep:
      return p['instruction'] as String;
    case OutboxType.moveStep:
      return p['direction'] == 'up' ? l10n.editMoveUp : l10n.editMoveDown;
    case OutboxType.rate:
      final comment = p['comment'] as String?;
      final stars = '★' * (p['stars'] as int);
      return comment == null || comment.isEmpty ? stars : '$stars $comment';
    case OutboxType.deleteRecipe || OutboxType.removeIngredient || OutboxType.removeStep:
      return p['name'] as String? ?? '';
    case OutboxType.deleteRating:
      return l10n.editDeleteMyRating;
  }
}

/// What the server has now for the field this command overwrote (from the 409 snapshot); null when unknown or
/// the command is not an overwrite.
String? serverValueText(AppLocalizations l10n, OutboxCommand c) {
  final s = c.serverSnapshot;
  if (s == null) return null;

  Map<String, dynamic>? item(String list) => [
        for (final e in s[list] as List? ?? const []) e as Map<String, dynamic>,
      ].where((e) => e['id'] == c.targetId).firstOrNull;

  switch (c.type) {
    case OutboxType.rename:
      return s['name'] as String;
    case OutboxType.setType:
      return l10n.enumsRecipeType('v${s['recipeType']}');
    case OutboxType.setOrigin:
      return l10n.enumsRecipeOrigin('v${s['origin']}');
    case OutboxType.setSeasonality:
      return l10n.enumsSeason('v${s['seasonality']}');
    case OutboxType.setDifficulty:
      final level = s['difficultyLevel'];
      return level == null ? l10n.commonNotSet : l10n.enumsDifficulty('v$level');
    case OutboxType.setMealsPerCook:
      return '${s['mealsPerCook']}';
    case OutboxType.setSuitableMealTypes:
      return _mealTypes(l10n, [for (final m in s['appropriateForMealTypes'] as List) m as int]);
    case OutboxType.updateIngredient:
      final i = item('ingredients');
      return i == null ? null : _ingredient(i['name'] as String, (i['quantity'] as num).toDouble(), i['unit'] as String? ?? '');
    case OutboxType.updateStep:
      return item('steps')?['instruction'] as String?;
    case OutboxType.createRecipe ||
          OutboxType.addIngredient ||
          OutboxType.addStep ||
          OutboxType.moveStep ||
          OutboxType.rate ||
          OutboxType.deleteRecipe ||
          OutboxType.removeIngredient ||
          OutboxType.removeStep ||
          OutboxType.deleteRating:
      return null;
  }
}

String _mealTypes(AppLocalizations l10n, List<int> types) =>
    types.isEmpty ? l10n.commonNotSet : (types.toList()..sort()).map((m) => l10n.enumsMealType('v$m')).join(', ');

String _ingredient(String name, double quantity, String unit) {
  final q = NumberFormat('#.##').format(quantity);
  return '$name — $q $unit'.trimRight();
}
