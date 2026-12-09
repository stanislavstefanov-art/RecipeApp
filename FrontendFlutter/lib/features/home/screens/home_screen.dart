import 'dart:math' as math;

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

/// The first screen (FL-17, "Plate"): the four daily areas as the quarters of one round plate in the middle of the
/// screen, today's Cook button at its centre, and the less frequent areas filling three corners around it (the date and
/// sync status take the fourth). Settings and light/dark are in the title bar.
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
      body: SafeArea(
        top: false,
        child: LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth;
          final plate = math.min(width - 32, 400.0);
          final cut = plate / 2 + 12;
          // Room for the corner words above and below the plate; a shorter screen scrolls a little instead.
          final height = math.max(constraints.maxHeight, 2 * cut + 220);
          final centre = Offset(width / 2, height / 2);
          final quarters = [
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
              line: summary.toBuy > 0 ? l10n.homeToBuyShort(summary.toBuy) : l10n.homeAllBought,
              onTap: () => open('/shopping'),
            ),
            PlateQuarter(
              key: const Key('home-cooked'),
              style: areaStyles[AppArea.cooked]!,
              label: l10n.homeStats,
              line: summary.mostCooked == null ? l10n.homeNothingCooked : l10n.homeMostCooked(summary.mostCooked!),
              onTap: () => open('/cooking-stats'),
            ),
          ];
          PlateCorner corner(CornerSide side, Rect area, AppArea a, String key, String label, String hint, String route) =>
              PlateCorner(
                side: side,
                area: area,
                cutCentre: centre,
                cutRadius: cut,
                style: areaStyles[a]!,
                label: label,
                hint: hint,
                labelKey: Key(key),
                onTap: () => open(route),
              );
          return SingleChildScrollView(
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(children: [
                corner(CornerSide.topRight, Rect.fromLTRB(width / 2 + 10, 0, width, centre.dy - 10), AppArea.expenses,
                    'home-expenses', l10n.expensesTitle,
                    spend == null
                        ? l10n.homeNoSpend
                        : l10n.homeMonthSpend('${money.format(spend.cents / 100)} ${spend.currency}'),
                    '/expenses'),
                corner(CornerSide.bottomLeft, Rect.fromLTRB(0, centre.dy + 10, width / 2 - 10, height), AppArea.people,
                    'home-people', l10n.homePeople, l10n.homePeopleCount(summary.people), '/people'),
                corner(CornerSide.bottomRight, Rect.fromLTRB(width / 2 + 10, centre.dy + 10, width, height),
                    AppArea.units, 'home-units', l10n.unitsTitle, l10n.homeUnitsHint, '/units'),
                Positioned(
                  left: 0,
                  top: 8,
                  width: width / 2,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '${date[0].toUpperCase()}${date.substring(1)}',
                        key: const Key('home-date'),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SyncStatusLine(),
                  ]),
                ),
                Positioned(
                  left: centre.dx - plate / 2,
                  top: centre.dy - plate / 2,
                  width: plate,
                  height: plate,
                  child: HomePlate(quarters: quarters, centre: PlateCookButton(meals: today)),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}
