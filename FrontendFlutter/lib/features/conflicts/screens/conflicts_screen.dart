import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/sync/outbox/outbox_command.dart';
import '../../../core/sync/outbox/outbox_descriptions.dart';
import '../../../core/sync/sync_providers.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../../recipes/providers/recipes_providers.dart';

/// Edits that could not be applied on the server: a field someone else changed too, something the server refused,
/// or an edit that was never confirmed. Nothing here is ever dropped without the user's choice.
class ConflictsScreen extends ConsumerWidget {
  const ConflictsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final parked = ref.watch(parkedCommandsProvider).value ?? const <OutboxCommand>[];
    final names = {
      for (final r in ref.watch(recipeListProvider).value ?? const []) r.recipe.id: r.recipe.name,
    };

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.cooked,
        title: l10n.conflictsTitle,
        count: parked.isEmpty ? null : parked.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
      ),
      body: parked.isEmpty
          ? Center(child: Text(l10n.conflictsEmpty, key: const Key('conflicts-empty')))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [for (final c in parked) _ConflictCard(command: c, recipeName: names[c.recipeId] ?? '—')],
            ),
    );
  }
}

class _ConflictCard extends ConsumerStatefulWidget {
  const _ConflictCard({required this.command, required this.recipeName});

  final OutboxCommand command;
  final String recipeName;

  @override
  ConsumerState<_ConflictCard> createState() => _ConflictCardState();
}

class _ConflictCardState extends ConsumerState<_ConflictCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Resolving changes the outbox, which removes this card (and disposes this widget) while `action` is still
    // finishing. Anything needed afterwards must be captured now: using `ref` after the await would throw and be
    // reported as a failure even though the resolve succeeded.
    final scheduler = ref.read(editSyncSchedulerProvider);
    setState(() => _busy = true);
    try {
      await action();
      scheduler.noteEdit();
    } on NetworkException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.conflictsNeedsConnection)));
    } on ServerUnavailableException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.conflictsNeedsConnection)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = widget.command;
    final resolver = ref.read(conflictResolverProvider);
    final serverValue = serverValueText(l10n, c);
    final kind = switch (c.status) {
      OutboxStatus.conflict => l10n.conflictKindConflict,
      OutboxStatus.stale => l10n.conflictKindStale,
      _ => l10n.conflictKindRejected,
    };

    return Card(
      key: Key('conflict-${c.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.conflictsRecipe(widget.recipeName), style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text('${commandLabel(l10n, c)} · $kind', style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            Text(l10n.conflictsYourChange, style: theme.textTheme.labelMedium),
            Text(myValueText(l10n, c), key: Key('mine-${c.id}')),
            if (serverValue != null) ...[
              const SizedBox(height: 8),
              Text(l10n.conflictsServerNow, style: theme.textTheme.labelMedium),
              Text(serverValue, key: Key('server-${c.id}')),
            ],
            if (c.status != OutboxStatus.conflict && c.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(c.errorMessage!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              if (c.status == OutboxStatus.conflict) ...[
                FilledButton.tonal(
                  key: Key('keep-mine-${c.id}'),
                  onPressed: _busy ? null : () => _run(() => resolver.keepMine(c)),
                  child: Text(l10n.conflictsKeepMine),
                ),
                FilledButton.tonal(
                  key: Key('keep-server-${c.id}'),
                  onPressed: _busy ? null : () => _run(() => resolver.keepServer(c)),
                  child: Text(l10n.conflictsKeepServer),
                ),
              ],
              if (c.status != OutboxStatus.conflict)
                OutlinedButton(
                  key: Key('discard-${c.id}'),
                  onPressed: _busy ? null : () => _run(() => resolver.discard(c)),
                  child: Text(l10n.conflictsDiscard),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
