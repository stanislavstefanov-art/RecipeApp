import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_status_line.dart';
import '../../../core/theme/area_style.dart';
import '../../meal_plans/data/meal_plan_repository.dart';
import '../providers/home_providers.dart';
import '../widgets/area_tiles.dart';
import '../widgets/today_card.dart';

/// The first screen (FL-17): today's meals when any are planned, four big cards for the daily areas, quick actions,
/// then a row for each less frequent area. Settings is the gear in the title bar. Everything here comes from the
/// phone's database, so the screen never waits on the network.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final summary = ref.watch(homeSummaryProvider);
    final today = ref.watch(todayMealsProvider).value ?? const <PlannedMeal>[];
    final locale = Localizations.localeOf(context).toLanguageTag();
    final spend = summary.monthSpend;
    final money = NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 2);
    void open(String route) => context.go(route);

    Widget card(AppArea area, String key, String label, String line, String route) => Expanded(
          child: AreaCard(key: Key(key), style: areaStyles[area]!, label: label, line: line, onTap: () => open(route)),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            key: const Key('open-settings'),
            icon: const Icon(Icons.settings_rounded),
            tooltip: l10n.navSettings,
            onPressed: () => open('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const SyncStatusLine(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (today.isNotEmpty) ...[
                TodayCard(key: const Key('today-card'), meals: today, toBuy: summary.toBuy),
                const SizedBox(height: 16),
              ],
              SizedBox(
                height: 140,
                child: Row(children: [
                  card(AppArea.recipes, 'home-recipes', l10n.recipesTitle, l10n.homeRecipesCount(summary.recipes),
                      '/recipes'),
                  const SizedBox(width: 12),
                  card(AppArea.plans, 'home-plans', l10n.plansTitle, l10n.homePlansCount(summary.plans), '/plans'),
                ]),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 140,
                child: Row(children: [
                  card(AppArea.shopping, 'home-shopping', l10n.homeShopping,
                      summary.toBuy > 0 ? l10n.homeToBuy(summary.toBuy) : l10n.homeAllBought, '/shopping'),
                  const SizedBox(width: 12),
                  card(
                      AppArea.cooked,
                      'home-cooked',
                      l10n.homeCooked,
                      summary.mostCooked == null ? l10n.homeNothingCooked : l10n.homeMostCooked(summary.mostCooked!),
                      '/cooking-stats'),
                ]),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ActionChip(
                  key: const Key('quick-new-recipe'),
                  avatar: const Icon(Icons.add),
                  label: Text(l10n.newRecipeTitle),
                  onPressed: () => open('/recipes/new'),
                ),
                ActionChip(
                  key: const Key('quick-import'),
                  avatar: const Icon(Icons.auto_awesome_outlined),
                  label: Text(l10n.importAction),
                  onPressed: () => open('/recipes/import'),
                ),
                ActionChip(
                  key: const Key('quick-suggest'),
                  avatar: const Icon(Icons.auto_awesome_outlined),
                  label: Text(l10n.suggestTitle),
                  onPressed: () => open('/plans/suggest'),
                ),
              ]),
              const SizedBox(height: 16),
              AreaRow(
                key: const Key('home-expenses'),
                style: areaStyles[AppArea.expenses]!,
                label: l10n.expensesTitle,
                hint: spend == null
                    ? l10n.homeNoSpend
                    : l10n.homeMonthSpend('${money.format(spend.cents / 100)} ${spend.currency}'),
                onTap: () => open('/expenses'),
              ),
              const SizedBox(height: 12),
              AreaRow(
                key: const Key('home-people'),
                style: areaStyles[AppArea.people]!,
                label: l10n.peopleTitle,
                hint: l10n.homePeopleHint,
                count: summary.people,
                onTap: () => open('/people'),
              ),
              const SizedBox(height: 12),
              AreaRow(
                key: const Key('home-units'),
                style: areaStyles[AppArea.units]!,
                label: l10n.unitsTitle,
                hint: l10n.homeUnitsHint,
                onTap: () => open('/units'),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
