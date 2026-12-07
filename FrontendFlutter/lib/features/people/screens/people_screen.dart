import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/db/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_providers.dart';
import '../providers/people_providers.dart';

/// Households and the people in them (read-only on the phone: they are managed in the web app). The same people are
/// who a planned meal is assigned to.
class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key});

  static List<int> _ints(String csv) => [for (final v in csv.split(',')) if (v.isNotEmpty) int.parse(v)];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final households = ref.watch(householdsWithPeopleProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.peopleTitle),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/settings')),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(syncControllerProvider.notifier).sync(manual: true),
        child: households.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
          data: (items) => items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(32),
                  children: [
                    Text(l10n.peopleEmpty, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(l10n.peopleEmptyDesc, textAlign: TextAlign.center),
                  ],
                )
              : ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                  for (final h in items) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(h.household.name,
                          key: Key('household-${h.household.id}'), style: Theme.of(context).textTheme.titleMedium),
                    ),
                    if (h.people.isEmpty)
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(l10n.peopleNoOne)),
                    for (final p in h.people)
                      ListTile(
                        key: Key('person-${p.id}'),
                        leading: const Icon(Icons.person_outline),
                        title: Text(p.name),
                        subtitle: _labels(l10n, p).isEmpty ? null : Text(_labels(l10n, p)),
                        onTap: () => _details(context, l10n, p),
                      ),
                  ],
                ]),
        ),
      ),
    );
  }

  static String _labels(AppLocalizations l10n, PersonRow p) => [
        for (final d in _ints(p.dietaryPreferences)) l10n.enumsDietaryPreference('v$d'),
        for (final c in _ints(p.healthConcerns)) l10n.enumsHealthConcern('v$c'),
      ].join(' · ');

  void _details(BuildContext context, AppLocalizations l10n, PersonRow p) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(p.name),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_ints(p.dietaryPreferences).isNotEmpty)
            Text('${l10n.peopleDiet}: ${[for (final d in _ints(p.dietaryPreferences)) l10n.enumsDietaryPreference('v$d')].join(', ')}'),
          if (_ints(p.healthConcerns).isNotEmpty)
            Text('${l10n.peopleHealth}: ${[for (final c in _ints(p.healthConcerns)) l10n.enumsHealthConcern('v$c')].join(', ')}'),
          if (p.dateOfBirth != null)
            Text('${l10n.peopleBorn}: ${DateFormat.yMMMd(locale).format(DateTime.parse(p.dateOfBirth!))}'),
          if (p.notes != null) Text('${l10n.peopleNotes}: ${p.notes}'),
          if (_ints(p.dietaryPreferences).isEmpty && _ints(p.healthConcerns).isEmpty && p.notes == null && p.dateOfBirth == null)
            Text(l10n.peopleNoDetails),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
      ),
    );
  }
}
