import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/l10n/app_localizations_en.dart';
import 'package:recipes_flutter/core/sync/sync_ports.dart';
import 'package:recipes_flutter/core/sync/sync_status_text.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime.utc(2026, 12, 6, 12);

  String text(SyncMeta meta, {bool running = false}) => syncStatusText(l10n, meta, now, running: running);

  test('running wins', () => expect(text(const SyncMeta(), running: true), 'Syncing…'));
  test('never synced', () => expect(text(const SyncMeta()), 'Not synced yet'));
  test('sign-in needed',
      () => expect(text(const SyncMeta(lastOutcome: SyncOutcome.signInNeeded)), 'Sign in again to sync'));
  test('failed', () => expect(text(const SyncMeta(lastOutcome: SyncOutcome.failed)), 'Sync failed — will retry later'));
  test('minutes, hours, days ago', () {
    expect(text(SyncMeta(lastSuccessAt: now.subtract(const Duration(minutes: 5)))), 'Synced 5 min ago');
    expect(text(SyncMeta(lastSuccessAt: now.subtract(const Duration(hours: 2)))), 'Synced 2 h ago');
    expect(text(SyncMeta(lastSuccessAt: now.subtract(const Duration(days: 3)))), 'Synced 3 days ago');
  });
}
