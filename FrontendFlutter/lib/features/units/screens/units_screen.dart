import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../../../core/l10n/error_messages.dart';
import '../api/units_api.dart';
import '../providers/units_providers.dart';

/// The measurement units: the list, adding one and deleting one. Needs a connection, since the list is shared on the
/// server; offline it shows one error line and a retry.
class UnitsScreen extends ConsumerStatefulWidget {
  const UnitsScreen({super.key});

  @override
  ConsumerState<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitsScreenState extends ConsumerState<UnitsScreen> {
  final _name = TextEditingController();
  final _abbreviation = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _abbreviation.dispose();
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty && _abbreviation.text.trim().isNotEmpty;

  /// Whether the change went through; a refusal shows its message and returns false.
  Future<bool> _run(Future<void> Function(UnitsApi api) change) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(unitsApiProvider);
    setState(() => _busy = true);
    try {
      await change(api);
      ref.invalidate(unitsProvider);
      return true;
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final name = _name.text.trim();
    final abbreviation = _abbreviation.text.trim();
    final done = await _run((api) => api.create(name, abbreviation));
    if (!done || !mounted) return;
    _name.clear();
    _abbreviation.clear();
    setState(() {});
  }

  Future<void> _delete(MeasurementUnit unit) async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.unitsConfirmDelete(unit.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(
              key: const Key('unit-delete-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.unitsDelete)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _run((api) => api.delete(unit.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final units = ref.watch(unitsProvider);

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.units,
        title: l10n.unitsTitle,
        count: units.value?.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.unitsAdd, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 3,
              child: TextField(
                key: const Key('unit-name'),
                controller: _name,
                decoration: InputDecoration(labelText: l10n.unitsName),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TextField(
                key: const Key('unit-abbreviation'),
                controller: _abbreviation,
                decoration: InputDecoration(labelText: l10n.unitsAbbreviation),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('unit-add'),
              onPressed: _valid && !_busy ? _add : null,
              child: Text(l10n.unitsAddAction),
            ),
          ),
          const SizedBox(height: 16),
          units.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
            error: (e, _) => Column(children: [
              Text(e is ApiException ? errorMessage(l10n, e) : l10n.errorsUnknown),
              TextButton(
                  key: const Key('units-retry'), onPressed: () => ref.invalidate(unitsProvider), child: Text(l10n.commonRetry)),
            ]),
            data: (items) => items.isEmpty
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.unitsEmpty)))
                : Column(children: [
                    for (final (n, u) in items.indexed)
                      ListTile(
                        key: Key('unit-${u.id}'),
                        tileColor: zebraColor(context, AppArea.units, n),
                        title: Text(u.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        subtitle: Text(u.abbreviation),
                        trailing: IconButton(
                          key: Key('unit-delete-${u.id}'),
                          icon: const Icon(Icons.delete_outline),
                          tooltip: l10n.unitsDelete,
                          onPressed: _busy ? null : () => _delete(u),
                        ),
                      ),
                  ]),
          ),
        ],
      ),
    );
  }
}
