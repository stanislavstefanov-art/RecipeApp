import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';

typedef FillChoice = ({bool isPlan, String id});

/// "Add to this list": pick one recipe or one meal plan. [recipes] and [plans] are (id, name) pairs. Returns null when
/// the user backs out.
Future<FillChoice?> askFillList(
  BuildContext context, {
  required List<(String, String)> recipes,
  required List<(String, String)> plans,
}) =>
    showDialog<FillChoice>(
      context: context,
      builder: (context) => _FillDialog(recipes: recipes, plans: plans),
    );

class _FillDialog extends StatefulWidget {
  const _FillDialog({required this.recipes, required this.plans});

  final List<(String, String)> recipes;
  final List<(String, String)> plans;

  @override
  State<_FillDialog> createState() => _FillDialogState();
}

class _FillDialogState extends State<_FillDialog> {
  bool _plan = false;
  String? _id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = _plan ? widget.plans : widget.recipes;
    return AlertDialog(
      title: Text(l10n.shoppingFill),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SegmentedButton<bool>(
          key: const Key('fill-kind'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: Text(l10n.shoppingFillRecipe)),
            ButtonSegment(value: true, label: Text(l10n.shoppingFillPlan)),
          ],
          selected: {_plan},
          onSelectionChanged: (s) => setState(() {
            _plan = s.first;
            _id = null;
          }),
        ),
        const SizedBox(height: 12),
        DropdownMenu<String>(
          key: Key(_plan ? 'fill-plan' : 'fill-recipe'),
          label: Text(_plan ? l10n.shoppingFillPlan : l10n.shoppingFillRecipe),
          expandedInsets: EdgeInsets.zero,
          enableFilter: true,
          requestFocusOnTap: true,
          dropdownMenuEntries: [for (final o in options) DropdownMenuEntry(value: o.$1, label: o.$2)],
          onSelected: (id) => setState(() => _id = id),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('fill-go'),
          onPressed: _id == null ? null : () => Navigator.pop(context, (isPlan: _plan, id: _id!)),
          child: Text(l10n.shoppingFillGo),
        ),
      ],
    );
  }
}
