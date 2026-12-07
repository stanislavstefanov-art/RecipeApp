import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';

typedef CookedInput = ({int servings, DateTime cookedOn, String? notes});

/// "I cooked this": servings, the date (today unless changed, never in the future) and an optional note.
/// Returns null when the user backs out.
Future<CookedInput?> askCooked(BuildContext context, {int servings = 2, DateTime? today}) => showDialog<CookedInput>(
      context: context,
      builder: (context) => _CookedDialog(servings: servings, today: today ?? DateTime.now()),
    );

class _CookedDialog extends StatefulWidget {
  const _CookedDialog({required this.servings, required this.today});

  final int servings;
  final DateTime today;

  @override
  State<_CookedDialog> createState() => _CookedDialogState();
}

class _CookedDialogState extends State<_CookedDialog> {
  late int _servings = widget.servings.clamp(1, 100);
  late DateTime _date = DateTime(widget.today.year, widget.today.month, widget.today.day);
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final last = DateTime(widget.today.year, widget.today.month, widget.today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(last.year - 5),
      lastDate: last,
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return AlertDialog(
      title: Text(l10n.cookedTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(l10n.cookedServings)),
            IconButton(
              key: const Key('cooked-less'),
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: _servings > 1 ? () => setState(() => _servings--) : null,
            ),
            Text('$_servings', key: const Key('cooked-servings')),
            IconButton(
              key: const Key('cooked-more'),
              icon: const Icon(Icons.add_circle_outline),
              onPressed: _servings < 100 ? () => setState(() => _servings++) : null,
            ),
          ]),
          OutlinedButton.icon(
            key: const Key('cooked-date'),
            onPressed: _pickDate,
            icon: const Icon(Icons.event),
            label: Text(DateFormat.yMMMd(locale).format(_date)),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('cooked-notes'),
            controller: _notes,
            maxLength: 500,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(labelText: l10n.cookedNotes),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('cooked-skip'),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cookedNotNow),
        ),
        FilledButton(
          key: const Key('cooked-log'),
          onPressed: () => Navigator.pop(context, (servings: _servings, cookedOn: _date, notes: _notes.text)),
          child: Text(l10n.cookedLog),
        ),
      ],
    );
  }
}
