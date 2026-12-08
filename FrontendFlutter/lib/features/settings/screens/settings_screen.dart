import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../../cooking_log/providers/cooking_log_providers.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/settings_api_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _intervals = [1, 3, 6, 12, 24];

  /// Online only: the server builds the file, the phone hands it to the share sheet.
  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final export = ref.read(lifeStyleBuddyExportProvider);
    try {
      final count = await export.run();
      if (count == 0) messenger.showSnackBar(SnackBar(content: Text(l10n.exportEmpty)));
    } on NetworkException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.exportNeedsConnection)));
    } on ServerUnavailableException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.exportNeedsConnection)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
    }
  }

  /// Deletes everything of the user's on the server after a clear warning, then brings the phone up to date (which
  /// empties it too). Offline shows one plain line; nothing is deleted then.
  Future<void> _clearData(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(userDataApiProvider);
    final sync = ref.read(syncControllerProvider.notifier);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsClearData),
        content: Text(l10n.settingsClearDataWarning),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(
            key: const Key('clear-data-confirm'),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.settingsClearDataAction),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await api.clearAll();
      await sync.sync(manual: true);
      messenger.showSnackBar(SnackBar(content: Text(l10n.settingsClearDataDone)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final running = ref.watch(syncControllerProvider).value?.running ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          if (session != null)
            ListTile(
              key: const Key('account-tile'),
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(session.displayName),
              subtitle: Text(session.email),
            ),
          ListTile(title: Text(l10n.settingsLanguage)),
          RadioGroup<String>(
            groupValue: settings.languageCode,
            onChanged: (v) => controller.setLanguage(v!),
            child: Column(children: [
              RadioListTile<String>(value: 'bg', title: Text(l10n.settingsLanguageBg)),
              RadioListTile<String>(value: 'en', title: Text(l10n.settingsLanguageEn)),
            ]),
          ),
          const Divider(),
          ListTile(title: Text(l10n.settingsTheme)),
          RadioGroup<String>(
            groupValue: settings.theme,
            onChanged: (v) => controller.setTheme(v!),
            child: Column(children: [
              for (final id in appThemeIds)
                RadioListTile<String>(
                  key: Key('theme-$id'),
                  value: id,
                  title: Text(l10n.settingsThemeName(id)),
                  secondary: CircleAvatar(radius: 10, backgroundColor: themeSeed(id)),
                ),
            ]),
          ),
          const Divider(),
          ListTile(title: Text(l10n.settingsSync)),
          const SyncStatusLine(),
          ListTile(
            title: Text(l10n.settingsPullInterval),
            trailing: DropdownButton<int>(
              value: _intervals.contains(settings.pullIntervalHours) ? settings.pullIntervalHours : 6,
              items: [
                for (final h in _intervals) DropdownMenuItem(value: h, child: Text(l10n.settingsHours(h))),
              ],
              onChanged: (h) => controller.setPullIntervalHours(h!),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.tonalIcon(
              key: const Key('sync-now'),
              onPressed: running ? null : () => ref.read(syncControllerProvider.notifier).sync(manual: true),
              icon: const Icon(Icons.sync),
              label: Text(l10n.settingsSyncNow),
            ),
          ),
          const Divider(),
          ListTile(title: Text(l10n.settingsCooking)),
          SwitchListTile(
            key: const Key('cooking-read-aloud'),
            title: Text(l10n.settingsCookingReadAloud),
            subtitle: Text(l10n.settingsCookingReadAloudHint),
            value: settings.cookingReadAloud,
            onChanged: controller.setCookingReadAloud,
          ),
          const Divider(),
          ListTile(title: Text(l10n.settingsData)),
          ListTile(
            key: const Key('open-people'),
            leading: const Icon(Icons.groups_outlined),
            title: Text(l10n.peopleTitle),
            onTap: () => context.go('/people'),
          ),
          ListTile(
            key: const Key('open-expenses'),
            leading: const Icon(Icons.receipt_long_outlined),
            title: Text(l10n.expensesTitle),
            onTap: () => context.go('/expenses'),
          ),
          ListTile(
            key: const Key('open-units'),
            leading: const Icon(Icons.straighten),
            title: Text(l10n.unitsTitle),
            onTap: () => context.go('/units'),
          ),
          ListTile(
            key: const Key('open-cooking-stats'),
            leading: const Icon(Icons.bar_chart),
            title: Text(l10n.statsTitle),
            onTap: () => context.go('/cooking-stats'),
          ),
          ListTile(
            key: const Key('export-lifestylebuddy'),
            leading: const Icon(Icons.ios_share),
            title: Text(l10n.exportTitle),
            subtitle: Text(l10n.exportHint),
            onTap: () => _export(context, ref),
          ),
          ListTile(
            key: const Key('clear-data'),
            leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
            title: Text(l10n.settingsClearData, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            onTap: () => _clearData(context, ref),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.authLogout),
            onTap: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }
}
