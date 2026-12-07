import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _intervals = [1, 3, 6, 12, 24];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final running = ref.watch(syncControllerProvider).value?.running ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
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
