import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/db/app_database.dart';
import '../../../core/l10n/app_localizations.dart';

typedef MealInput = ({RecipeRow recipe, DateTime date, int mealType, List<PersonRow> people});

/// "Add a meal": which recipe, which day, which meal, and who eats it (everyone in the household by default).
/// Returns null when the user backs out.
Future<MealInput?> askMeal(
  BuildContext context, {
  required List<RecipeRow> recipes,
  required List<PersonRow> people,
  DateTime? today,
  DateTime? initialDate,
}) =>
    showDialog<MealInput>(
      context: context,
      builder: (context) => _MealDialog(
        recipes: recipes,
        people: people,
        today: today ?? DateTime.now(),
        initialDate: initialDate,
      ),
    );

class _MealDialog extends StatefulWidget {
  const _MealDialog({required this.recipes, required this.people, required this.today, this.initialDate});

  final List<RecipeRow> recipes;
  final List<PersonRow> people;
  final DateTime today;
  final DateTime? initialDate;

  @override
  State<_MealDialog> createState() => _MealDialogState();
}

class _MealDialogState extends State<_MealDialog> {
  RecipeRow? _recipe;
  late DateTime _date = widget.initialDate ?? DateTime(widget.today.year, widget.today.month, widget.today.day);
  int _mealType = 3;
  late final Set<String> _selected = {for (final p in widget.people) p.id};

  Future<void> _pickDate() async {
    final today = DateTime(widget.today.year, widget.today.month, widget.today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 2),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final canSave = _recipe != null && _selected.isNotEmpty;
    final recipes = [...widget.recipes]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return AlertDialog(
      title: Text(l10n.planAddMeal),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownMenu<RecipeRow>(
              key: const Key('meal-recipe'),
              label: Text(l10n.planMealRecipe),
              expandedInsets: EdgeInsets.zero,
              enableFilter: true,
              requestFocusOnTap: true,
              dropdownMenuEntries: [for (final r in recipes) DropdownMenuEntry(value: r, label: r.name)],
              onSelected: (r) => setState(() => _recipe = r),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('meal-date'),
              onPressed: _pickDate,
              icon: const Icon(Icons.event),
              label: Text(DateFormat.yMMMEd(locale).format(_date)),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: const Key('meal-type'),
              initialValue: _mealType,
              decoration: InputDecoration(labelText: l10n.planMealType),
              items: [for (final v in [1, 2, 3, 4]) DropdownMenuItem(value: v, child: Text(l10n.enumsMealType('v$v')))],
              onChanged: (v) => setState(() => _mealType = v!),
            ),
            const SizedBox(height: 12),
            Text(l10n.planMealWho, style: Theme.of(context).textTheme.labelLarge),
            if (widget.people.isEmpty) Text(l10n.planNoPeople),
            for (final p in widget.people)
              CheckboxListTile(
                key: Key('meal-person-${p.id}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(p.name),
                value: _selected.contains(p.id),
                onChanged: (on) => setState(() => on! ? _selected.add(p.id) : _selected.remove(p.id)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('meal-save'),
          onPressed: canSave
              ? () => Navigator.pop(context, (
                    recipe: _recipe!,
                    date: _date,
                    mealType: _mealType,
                    people: [for (final p in widget.people) if (_selected.contains(p.id)) p],
                  ))
              : null,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
