import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../data/meal_plan_outbox.dart';
import '../providers/meal_plan_providers.dart';

class MealPlansScreen extends ConsumerWidget {
  const MealPlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final plans = ref.watch(mealPlansProvider);
    final rejected = ref.watch(mealPlanRejectedProvider).value ?? const <MealPlanCommand>[];
    final short = DateFormat.MMMd(locale);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.plansTitle),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/recipes')),
        actions: [
          IconButton(
            key: const Key('suggest-plan'),
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: l10n.suggestTitle,
            onPressed: () => context.go('/plans/suggest'),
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
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final s = items[i];
                          final range = s.firstDate == null
                              ? l10n.planNoMeals
                              : '${short.format(DateTime.parse(s.firstDate!))} – ${short.format(DateTime.parse(s.lastDate!))}'
                                  ' · ${l10n.plansMeals(s.entryCount)}';
                          return ListTile(
                            key: Key('plan-${s.plan.id}'),
                            leading: const Icon(Icons.calendar_month_outlined),
                            title: Text(s.plan.name),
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
