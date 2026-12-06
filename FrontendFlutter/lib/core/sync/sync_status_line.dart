import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_providers.dart';
import '../l10n/app_localizations.dart';
import 'outbox/outbox_command.dart';
import 'sync_ports.dart';
import 'sync_providers.dart';
import 'sync_status_text.dart';

/// "Synced 5 min ago", plus how many of the phone's edits are waiting or need the user.
class SyncStatusLine extends ConsumerWidget {
  const SyncStatusLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(syncControllerProvider).value;
    if (status == null) return const SizedBox.shrink();
    final counts = ref.watch(outboxCountsProvider).value ?? const OutboxCounts(pending: 0, parked: 0);
    final theme = Theme.of(context);
    final text = syncStatusText(l10n, status.meta, DateTime.now().toUtc(), running: status.running);
    final needsSignIn = status.meta.lastOutcome == SyncOutcome.signInNeeded && !status.running;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(text, style: theme.textTheme.bodySmall, key: const Key('sync-status'))),
              if (needsSignIn)
                TextButton(
                  onPressed: () => ref.read(sessionProvider.notifier).logout(),
                  child: Text(l10n.syncSignInAction),
                ),
            ],
          ),
          if (counts.pending > 0)
            Text(
              l10n.syncChangesWaiting(counts.pending),
              key: const Key('sync-waiting'),
              style: theme.textTheme.bodySmall,
            ),
          if (counts.parked > 0)
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.syncNeedsAttention(counts.parked),
                    key: const Key('sync-attention'),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                  ),
                ),
                TextButton(
                  key: const Key('sync-review'),
                  onPressed: () => context.go('/conflicts'),
                  child: Text(l10n.syncReview),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
