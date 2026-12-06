import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../l10n/app_localizations.dart';
import 'sync_ports.dart';
import 'sync_providers.dart';
import 'sync_status_text.dart';

class SyncStatusLine extends ConsumerWidget {
  const SyncStatusLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(syncControllerProvider).value;
    if (status == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final text = syncStatusText(l10n, status.meta, DateTime.now().toUtc(), running: status.running);
    final needsSignIn = status.meta.lastOutcome == SyncOutcome.signInNeeded && !status.running;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(text, style: theme.textTheme.bodySmall, key: const Key('sync-status'))),
          if (needsSignIn)
            TextButton(
              onPressed: () => ref.read(sessionProvider.notifier).logout(),
              child: Text(l10n.syncSignInAction),
            ),
        ],
      ),
    );
  }
}
