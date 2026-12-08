import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../logic/recipe_search.dart';

/// The recipe list filters: type, source, kind and minimum rating. Returns the new filter, or null when dismissed.
Future<RecipeFilter?> askRecipeFilter(BuildContext context, RecipeFilter current) => showModalBottomSheet<RecipeFilter>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _FilterSheet(current: current),
    );

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.current});

  final RecipeFilter current;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late int? _type = widget.current.type;
  late RecipeSource _source = widget.current.source;
  late int? _origin = widget.current.origin;
  late int? _stars = widget.current.minStars;

  RecipeFilter get _filter => RecipeFilter(type: _type, source: _source, origin: _origin, minStars: _stars);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.filterTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              key: const Key('filter-type'),
              initialValue: _type,
              decoration: InputDecoration(labelText: l10n.filterType),
              items: [
                DropdownMenuItem(value: null, child: Text(l10n.filterAll)),
                for (final t in const [1, 2, 3]) DropdownMenuItem(value: t, child: Text(l10n.enumsRecipeType('v$t'))),
              ],
              onChanged: (v) => setState(() => _type = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<RecipeSource>(
              key: const Key('filter-source'),
              initialValue: _source,
              decoration: InputDecoration(labelText: l10n.filterSource),
              items: [
                DropdownMenuItem(value: RecipeSource.all, child: Text(l10n.filterAll)),
                DropdownMenuItem(value: RecipeSource.manual, child: Text(l10n.filterSourceManual)),
                DropdownMenuItem(value: RecipeSource.imported, child: Text(l10n.filterSourceImported)),
              ],
              onChanged: (v) => setState(() => _source = v ?? RecipeSource.all),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              key: const Key('filter-origin'),
              initialValue: _origin,
              decoration: InputDecoration(labelText: l10n.filterOrigin),
              items: [
                DropdownMenuItem(value: null, child: Text(l10n.filterAll)),
                for (final o in const [1, 2, 3]) DropdownMenuItem(value: o, child: Text(l10n.enumsRecipeOrigin('v$o'))),
              ],
              onChanged: (v) => setState(() => _origin = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              key: const Key('filter-stars'),
              initialValue: _stars,
              decoration: InputDecoration(labelText: l10n.filterStars),
              items: [
                DropdownMenuItem(value: null, child: Text(l10n.filterAll)),
                for (final s in const [1, 2, 3, 4, 5]) DropdownMenuItem(value: s, child: Text(l10n.filterStarsUp(s))),
              ],
              onChanged: (v) => setState(() => _stars = v),
            ),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                key: const Key('filter-clear'),
                onPressed: () => Navigator.pop(context, const RecipeFilter()),
                child: Text(l10n.filterClear),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('filter-apply'),
                onPressed: () => Navigator.pop(context, _filter),
                child: Text(l10n.filterApply),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
