import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/db/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/sync/sync_providers.dart';
import '../../recipes/widgets/edit_dialogs.dart';
import '../api/people_api.dart';
import '../data/reference_repository.dart';
import '../providers/people_providers.dart';
import '../widgets/person_dialogs.dart';

/// Households and the people in them, and setting them up. Changes need a connection (they are sent at once, not
/// queued) and are followed by a sync. The same people are who a planned meal is assigned to.
class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key});

  static List<int> _ints(String csv) => [for (final v in csv.split(',')) if (v.isNotEmpty) int.parse(v)];

  /// Sends one change, then re-reads households and people from the server. Offline or asleep, shows one error line.
  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function(PeopleApi api) change) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(peopleApiProvider);
    final sync = ref.read(syncControllerProvider.notifier);
    try {
      await change(api);
      await sync.sync(manual: true);
      messenger.showSnackBar(SnackBar(content: Text(l10n.peopleDone)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
    }
  }

  Future<bool> _confirm(BuildContext context, String text, String action, Key key) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false), child: Text(AppLocalizations.of(context).commonCancel)),
            FilledButton(key: key, onPressed: () => Navigator.pop(context, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<void> _newHousehold(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final name = await askText(context, title: l10n.peopleNewHousehold, label: l10n.peopleHouseholdName);
    if (name == null || !context.mounted) return;
    await _run(context, ref, (api) => api.createHousehold(name));
  }

  Future<void> _addPerson(BuildContext context, WidgetRef ref, String householdId) async {
    final input = await askNewPerson(context, today: DateTime.now());
    if (input == null || !context.mounted) return;
    await _run(
      context,
      ref,
      (api) => api.createPerson(NewPerson(
        name: input.name,
        householdId: householdId,
        dateOfBirth: input.dateOfBirth,
        gender: input.gender,
        dietaryPreferences: input.dietaryPreferences,
        healthConcerns: input.healthConcerns,
        notes: input.notes,
      )),
    );
  }

  Future<void> _addExisting(
      BuildContext context, WidgetRef ref, HouseholdWithPeople target, List<HouseholdWithPeople> all) async {
    final here = {for (final p in target.people) p.id};
    final others = <String, String>{
      for (final h in all)
        for (final p in h.people)
          if (!here.contains(p.id)) p.id: p.name,
    };
    final personId = await askExistingPerson(context, [for (final e in others.entries) (e.key, e.value)]);
    if (personId == null || !context.mounted) return;
    await _run(context, ref, (api) => api.addMember(target.household.id, personId));
  }

  Future<void> _deleteHousehold(BuildContext context, WidgetRef ref, HouseholdRow h) async {
    final l10n = AppLocalizations.of(context);
    final ok = await _confirm(
        context, l10n.peopleDeleteHouseholdConfirm, l10n.peopleDeleteHousehold, const Key('confirm-delete-household'));
    if (!ok || !context.mounted) return;
    await _run(context, ref, (api) => api.deleteHousehold(h.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final households = ref.watch(householdsWithPeopleProvider);

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.people,
        title: l10n.peopleTitle,
        count: households.value?.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
      ),
      floatingActionButton: AreaFab(
        key: const Key('new-household-fab'),
        area: AppArea.people,
        label: l10n.peopleNewHousehold,
        onPressed: () => _newHousehold(context, ref),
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
                    AreaSectionLabel(
                        h.household.name,
                        key: Key('household-${h.household.id}'),
                        area: AppArea.people,
                        trailing: PopupMenuButton<String>(
                          key: Key('household-menu-${h.household.id}'),
                          onSelected: (v) => switch (v) {
                            'person' => _addPerson(context, ref, h.household.id),
                            'existing' => _addExisting(context, ref, h, items),
                            _ => _deleteHousehold(context, ref, h.household),
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'person', child: Text(l10n.peopleAddPerson)),
                            PopupMenuItem(value: 'existing', child: Text(l10n.peopleAddExisting)),
                            PopupMenuItem(value: 'delete', child: Text(l10n.peopleDeleteHousehold)),
                          ],
                        ),
                    ),
                    if (h.people.isEmpty)
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(l10n.peopleNoOne)),
                    for (final (n, p) in h.people.indexed)
                      ListTile(
                        key: Key('person-${p.id}'),
                        tileColor: zebraColor(context, AppArea.people, n),
                        leading: Icon(Icons.person_outline, color: areaStyles[AppArea.people]!.color),
                        title: Text(p.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        subtitle: _labels(l10n, p).isEmpty ? null : Text(_labels(l10n, p)),
                        onTap: () => _details(context, ref, l10n, p),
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

  Future<void> _details(BuildContext context, WidgetRef ref, AppLocalizations l10n, PersonRow p) async {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final remove = await showDialog<bool>(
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
        actions: [
          TextButton(
              key: Key('delete-person-${p.id}'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.peopleDeletePerson)),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose)),
        ],
      ),
    );
    if (remove != true || !context.mounted) return;
    final ok = await _confirm(
        context, l10n.peopleDeletePersonConfirm, l10n.peopleDeletePerson, const Key('confirm-delete-person'));
    if (!ok || !context.mounted) return;
    await _run(context, ref, (api) => api.deletePerson(p.id));
  }
}
