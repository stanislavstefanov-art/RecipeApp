import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../api/meal_plan_dto.dart';

typedef AssignmentInput = ({String recipeId, String recipeName, double portion, String? notes});

/// Edits what one person eats at a meal: the recipe, the portion multiplier and notes. Null when cancelled.
Future<AssignmentInput?> askAssignment(
  BuildContext context, {
  required MealPlanAssignment current,
  required List<(String, String)> recipes,
}) =>
    showDialog<AssignmentInput>(
      context: context,
      builder: (context) => _AssignmentDialog(current: current, recipes: recipes),
    );

class _AssignmentDialog extends StatefulWidget {
  const _AssignmentDialog({required this.current, required this.recipes});

  final MealPlanAssignment current;
  final List<(String, String)> recipes;

  @override
  State<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<_AssignmentDialog> {
  late String _recipeId = widget.current.assignedRecipeId;
  late final _portion = TextEditingController(text: _format(widget.current.portionMultiplier));
  late final _notes = TextEditingController(text: widget.current.notes ?? '');

  static String _format(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    _portion.dispose();
    _notes.dispose();
    super.dispose();
  }

  double? get _value => double.tryParse(_portion.text.trim().replaceAll(',', '.'));

  bool get _valid => _recipeId.isNotEmpty && (_value ?? 0) > 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The current recipe stays selectable even if it is not (or no longer) in the recipe list.
    final options = [
      if (!widget.recipes.any((r) => r.$1 == widget.current.assignedRecipeId) && widget.current.assignedRecipeId.isNotEmpty)
        (widget.current.assignedRecipeId, widget.current.assignedRecipeName),
      ...widget.recipes,
    ];
    return AlertDialog(
      title: Text(widget.current.personName),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            key: const Key('assignment-recipe'),
            initialValue: options.any((r) => r.$1 == _recipeId) ? _recipeId : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.planAssignedRecipe),
            items: [for (final r in options) DropdownMenuItem(value: r.$1, child: Text(r.$2, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _recipeId = v ?? ''),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('assignment-portion'),
            controller: _portion,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.planPortion),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('assignment-notes'),
            controller: _notes,
            maxLines: 3,
            decoration: InputDecoration(labelText: l10n.planNotes),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('dialog-save'),
          onPressed: _valid
              ? () => Navigator.pop(context, (
                    recipeId: _recipeId,
                    recipeName: options.firstWhere((r) => r.$1 == _recipeId).$2,
                    portion: _value!,
                    notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                  ))
              : null,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
