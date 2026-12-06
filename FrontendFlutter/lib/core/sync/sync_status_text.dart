import '../l10n/app_localizations.dart';
import 'sync_ports.dart';

String syncStatusText(AppLocalizations l10n, SyncMeta meta, DateTime now, {required bool running}) {
  if (running) return l10n.syncRunning;
  switch (meta.lastOutcome) {
    case SyncOutcome.signInNeeded:
      return l10n.syncSignInNeeded;
    case SyncOutcome.failed:
      return l10n.syncFailed;
    case SyncOutcome.synced:
    case null:
      break;
  }
  final last = meta.lastSuccessAt;
  if (last == null) return l10n.syncNever;
  final ago = now.difference(last);
  if (ago.inHours < 1) return l10n.syncMinutesAgo(ago.inMinutes.clamp(0, 59));
  if (ago.inDays < 1) return l10n.syncHoursAgo(ago.inHours);
  return l10n.syncDaysAgo(ago.inDays);
}
