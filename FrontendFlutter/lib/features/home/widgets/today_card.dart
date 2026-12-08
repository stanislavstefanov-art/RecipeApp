import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../meal_plans/data/meal_plan_repository.dart';

/// Today's planned meals at the top of the home screen, each with a Cook button straight into cooking mode. Shown only
/// when something is planned for today.
class TodayCard extends StatelessWidget {
  const TodayCard({super.key, required this.meals, required this.toBuy});

  final List<PlannedMeal> meals;
  final int toBuy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final plans = areaStyles[AppArea.plans]!;
    final shopping = areaStyles[AppArea.shopping]!;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: plans.color.withValues(alpha: 0.35)),
      ),
      color: Color.lerp(theme.colorScheme.surface, plans.color, 0.08),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            l10n.homeToday.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(color: plans.color, fontWeight: FontWeight.w800, letterSpacing: 1),
          ),
          for (final m in meals)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Icon(Icons.restaurant_rounded, size: 20, color: plans.color),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: m.recipeHere ? () => context.go('/recipes/${m.entry.recipeId}') : null,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        m.entry.recipeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        l10n.enumsMealType('v${m.entry.mealType}'),
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ]),
                  ),
                ),
                FilledButton.tonalIcon(
                  key: Key('today-cook-${m.entry.id}'),
                  onPressed: m.recipeHere ? () => context.go('/recipes/${m.entry.recipeId}/cook') : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(l10n.homeCook),
                ),
              ]),
            ),
          if (toBuy > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('today-to-buy'),
                onPressed: () => context.go('/shopping'),
                icon: Icon(shopping.icon, color: shopping.color, size: 20),
                label: Text(l10n.homeToBuy(toBuy)),
              ),
            ),
        ]),
      ),
    );
  }
}
