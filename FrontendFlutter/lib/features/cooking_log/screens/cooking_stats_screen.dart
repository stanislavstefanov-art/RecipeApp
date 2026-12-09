import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../providers/cooking_log_providers.dart';

/// "What have I cooked most": every recipe with how often and when last, from the local cooking log.
class CookingStatsScreen extends ConsumerWidget {
  const CookingStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final stats = ref.watch(cookingStatsProvider);

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.cooked,
        title: l10n.statsTitle,
        count: stats.value?.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
      ),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (items) => items.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.statsEmpty)))
            : ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(l10n.statsDescription, style: Theme.of(context).textTheme.bodySmall),
                  ),
                  for (final (n, s) in items.indexed)
                    ListTile(
                      key: Key('stat-${s.recipeId}'),
                      tileColor: zebraColor(context, AppArea.cooked, n),
                      title: Text(s.recipeName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      subtitle: Text(
                          '${l10n.statsLastCooked}: ${DateFormat.yMMMd(locale).format(DateTime.parse(s.lastCookedOn))}'),
                      trailing: AreaPill(area: AppArea.cooked, text: l10n.statsTimes(s.timesCooked)),
                      onTap: () => context.push('/recipes/${s.recipeId}'),
                    ),
                ],
              ),
      ),
    );
  }
}
