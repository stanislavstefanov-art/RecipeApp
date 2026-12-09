import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../../../core/theme/area_style.dart';
import '../../meal_plans/data/meal_plan_repository.dart';
import '../providers/home_providers.dart';
import '../widgets/plate.dart';

/// The first screen (FL-17, "Plate"): today's date, the four daily areas as the quarters of one round plate with today's
/// Cook button in the middle, then a box for each less frequent area. Settings and light/dark are in the title bar.
/// Everything here comes from the phone's database, so the screen never waits on the network.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final summary = ref.watch(homeSummaryProvider);
    final today = ref.watch(todayMealsProvider).value ?? const <PlannedMeal>[];
    final now = ref.watch(homeClockProvider)();
    final locale = Localizations.localeOf(context).toLanguageTag();
    final spend = summary.monthSpend;
    final money = NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 2);
    final date = DateFormat.MMMMEEEEd(locale).format(now);
    final dark = theme.brightness == Brightness.dark;
    void open(String route) => context.go(route);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            key: const Key('toggle-brightness'),
            icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            tooltip: dark ? l10n.settingsBrightnessLight : l10n.settingsBrightnessDark,
            onPressed: () => ref.read(settingsProvider.notifier).setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
          ),
          IconButton(
            key: const Key('open-settings'),
            icon: const Icon(Icons.settings_rounded),
            tooltip: l10n.navSettings,
            onPressed: () => open('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            '${date[0].toUpperCase()}${date.substring(1)}',
            key: const Key('home-date'),
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          HomePlate(
            quarters: [
              PlateQuarter(
                key: const Key('home-recipes'),
                style: areaStyles[AppArea.recipes]!,
                label: l10n.recipesTitle,
                line: l10n.homeRecipesCount(summary.recipes),
                onTap: () => open('/recipes'),
              ),
              PlateQuarter(
                key: const Key('home-plans'),
                style: areaStyles[AppArea.plans]!,
                label: l10n.plansTitle,
                line: l10n.homePlansCount(summary.plans),
                onTap: () => open('/plans'),
              ),
              PlateQuarter(
                key: const Key('home-shopping'),
                style: areaStyles[AppArea.shopping]!,
                label: l10n.homeShopping,
                line: summary.toBuy > 0 ? l10n.homeToBuy(summary.toBuy) : l10n.homeAllBought,
                onTap: () => open('/shopping'),
              ),
              PlateQuarter(
                key: const Key('home-cooked'),
                style: areaStyles[AppArea.cooked]!,
                label: l10n.homeCooked,
                line: summary.mostCooked == null ? l10n.homeNothingCooked : l10n.homeMostCooked(summary.mostCooked!),
                onTap: () => open('/cooking-stats'),
              ),
            ],
            centre: PlateCookButton(meals: today),
          ),
          const SizedBox(height: 24),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: AreaBox(
                  key: const Key('home-expenses'),
                  style: areaStyles[AppArea.expenses]!,
                  label: l10n.expensesTitle,
                  hint: spend == null
                      ? l10n.homeNoSpend
                      : l10n.homeMonthSpend('${money.format(spend.cents / 100)} ${spend.currency}'),
                  onTap: () => open('/expenses'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AreaBox(
                  key: const Key('home-people'),
                  style: areaStyles[AppArea.people]!,
                  label: l10n.homePeople,
                  hint: l10n.homePeopleCount(summary.people),
                  onTap: () => open('/people'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AreaBox(
                  key: const Key('home-units'),
                  style: areaStyles[AppArea.units]!,
                  label: l10n.unitsTitle,
                  hint: l10n.homeUnitsHint,
                  onTap: () => open('/units'),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          const SyncStatusLine(),
        ],
      ),
    );
  }
}
