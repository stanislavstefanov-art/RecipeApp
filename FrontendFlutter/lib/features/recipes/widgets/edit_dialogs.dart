import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/voice/dictation_button.dart';

typedef IngredientInput = ({String name, double quantity, String unit});

/// A one-field dialog. Returns the trimmed text, or null when cancelled or empty.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String? initial,
  bool multiline = false,
}) =>
    showDialog<String>(
      context: context,
      builder: (context) => _TextDialog(title: title, label: label, initial: initial, multiline: multiline),
    );

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.label, this.initial, this.multiline = false});

  final String title;
  final String label;
  final String? initial;
  final bool multiline;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('dialog-text'),
        controller: _controller,
        autofocus: true,
        minLines: widget.multiline ? 2 : 1,
        maxLines: widget.multiline ? 5 : 1,
        decoration: InputDecoration(labelText: widget.label, suffixIcon: DictationButton(controller: _controller)),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('dialog-save'),
          onPressed: () {
            final text = _controller.text.trim();
            Navigator.pop(context, text.isEmpty ? null : text);
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

/// Name, quantity and unit. Returns null when cancelled.
Future<IngredientInput?> askIngredient(BuildContext context, {required String title, IngredientInput? initial}) =>
    showDialog<IngredientInput>(
      context: context,
      builder: (context) => _IngredientDialog(title: title, initial: initial),
    );

class _IngredientDialog extends StatefulWidget {
  const _IngredientDialog({required this.title, this.initial});

  final String title;
  final IngredientInput? initial;

  @override
  State<_IngredientDialog> createState() => _IngredientDialogState();
}

class _IngredientDialogState extends State<_IngredientDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(text: widget.initial?.name);
  late final TextEditingController _quantity =
      TextEditingController(text: widget.initial == null ? '' : _plain(widget.initial!.quantity));
  late final TextEditingController _unit = TextEditingController(text: widget.initial?.unit);

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('ingredient-name'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.editIngredientName, suffixIcon: DictationButton(controller: _name)),
              validator: (v) => (v == null || v.trim().isEmpty) ? l10n.validationRequired : null,
            ),
            TextFormField(
              key: const Key('ingredient-quantity'),
              controller: _quantity,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.editQuantity),
              validator: (v) => (_parse(v) ?? 0) > 0 ? null : l10n.validationNumber,
            ),
            TextFormField(
              key: const Key('ingredient-unit'),
              controller: _unit,
              decoration: InputDecoration(labelText: l10n.editUnit),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('dialog-save'),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, (name: _name.text.trim(), quantity: _parse(_quantity.text)!, unit: _unit.text.trim()));
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
/// Pick one value. `null` is a valid choice when [options] has a null key, so the result says whether the user picked at all.
Future<({bool picked, T? value})> pickOne<T>(
  BuildContext context, {
  required String title,
  required Map<T?, String> options,
  required T? current,
}) async {
  final result = await showDialog<({T? value})>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(title),
      children: [
        for (final entry in options.entries)
          ListTile(
            key: Key('option-${entry.key}'),
            title: Text(entry.value),
            trailing: entry.key == current ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, (value: entry.key)),
          ),
      ],
    ),
  );
  return (picked: result != null, value: result?.value);
}

/// Pick any number of values. Returns null when cancelled.
Future<List<int>?> pickMany(
  BuildContext context, {
  required String title,
  required Map<int, String> options,
  required Set<int> current,
}) {
  final selected = {...current};
  final l10n = AppLocalizations.of(context);
  return showDialog<List<int>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in options.entries)
              CheckboxListTile(
                key: Key('option-${entry.key}'),
                title: Text(entry.value),
                value: selected.contains(entry.key),
                onChanged: (on) => setState(() => on! ? selected.add(entry.key) : selected.remove(entry.key)),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
          FilledButton(
            key: const Key('dialog-save'),
            onPressed: () => Navigator.pop(context, (selected.toList()..sort())),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    ),
  );
}

double? _parse(String? text) => double.tryParse((text ?? '').trim().replaceAll(',', '.'));

String _plain(double value) => value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';
