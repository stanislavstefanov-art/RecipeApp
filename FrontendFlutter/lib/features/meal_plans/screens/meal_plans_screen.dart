import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../../../core/sync/sync_providers.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../../recipes/widgets/edit_dialogs.dart';
import '../../../core/sync/sync_status_line.dart';
import '../data/meal_plan_outbox.dart';
import '../providers/meal_plan_providers.dart';

class MealPlansScreen extends ConsumerWidget {
  const MealPlansScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(mealPlanRepositoryProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    final households = await ref.read(referenceRepositoryProvider).households();
    if (!context.mounted) return;
    if (households.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.planNeedsHousehold)));
      return;
    }
    final name = await askText(context, title: l10n.planNew, label: l10n.planNewName);
    if (name == null) return;
    final id = await repo.createPlan(name: name, householdId: households.first.household.id);
    scheduler.noteEdit();
    if (context.mounted) context.go('/plans/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final plans = ref.watch(mealPlansProvider);
    final rejected = ref.watch(mealPlanRejectedProvider).value ?? const <MealPlanCommand>[];
    final short = DateFormat.MMMd(locale);

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.plans,
        title: l10n.plansTitle,
        count: plans.value?.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
      ),
      floatingActionButton: AreaSpeedDial(
        key: const Key('plans-fab'),
        area: AppArea.plans,
        tooltip: l10n.planNew,
        actions: [
          DialAction(
            key: const Key('new-plan-fab'),
            icon: Icons.edit_calendar_outlined,
            label: l10n.planNew,
            onTap: () => _create(context, ref),
          ),
          DialAction(
            key: const Key('suggest-plan'),
            icon: Icons.auto_awesome_outlined,
            label: l10n.suggestTitle,
            onTap: () => context.go('/plans/suggest'),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusLine(),
          if (rejected.isNotEmpty) RejectedPlanChanges(commands: rejected),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(syncControllerProvider.notifier).sync(manual: true),
              child: plans.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
                data: (items) => items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(32),
                        children: [
                          Text(l10n.plansEmpty,
                              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(l10n.plansEmptyDesc, textAlign: TextAlign.center),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox.shrink(),
                        itemBuilder: (context, i) {
                          final s = items[i];
                          final range = s.firstDate == null
                              ? l10n.planNoMeals
                              : '${short.format(DateTime.parse(s.firstDate!))} – ${short.format(DateTime.parse(s.lastDate!))}'
                                  ' · ${l10n.plansMeals(s.entryCount)}';
                          return ListTile(
                            key: Key('plan-${s.plan.id}'),
                            tileColor: zebraColor(context, AppArea.plans, i),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: Icon(Icons.calendar_month_outlined, color: areaStyles[AppArea.plans]!.color),
                            title: Text(s.plan.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                            subtitle: Text(range),
                            onTap: () => context.go('/plans/${s.plan.id}'),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Plan changes the server refused (for example swapping a meal someone removed elsewhere). Nothing is dropped
/// silently: each one stays here until the owner dismisses it.
class RejectedPlanChanges extends ConsumerWidget {
  const RejectedPlanChanges({super.key, required this.commands});

  final List<MealPlanCommand> commands;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      key: const Key('plans-rejected'),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.plansRejectedTitle, style: theme.textTheme.titleSmall),
            for (final c in commands)
              Row(children: [
                Expanded(
                  child: Text(
                    '${l10n.planCommandLabel(c.type.name)}${c.errorMessage == null ? '' : ' — ${c.errorMessage}'}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  key: Key('plan-dismiss-${c.id}'),
                  onPressed: () => ref.read(mealPlanRepositoryProvider).dismiss(c),
                  child: Text(l10n.shoppingDismiss),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}
