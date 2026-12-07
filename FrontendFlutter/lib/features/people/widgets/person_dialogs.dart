import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';

/// What the add-person form collects (the household is the one it was opened from).
class PersonInput {
  const PersonInput({
    required this.name,
    required this.dateOfBirth,
    required this.gender,
    required this.dietaryPreferences,
    required this.healthConcerns,
    this.notes,
  });

  final String name;

  /// `yyyy-MM-dd`.
  final String dateOfBirth;
  final int gender;
  final List<int> dietaryPreferences;
  final List<int> healthConcerns;
  final String? notes;
}

Future<PersonInput?> askNewPerson(BuildContext context, {required DateTime today}) =>
    showDialog<PersonInput>(context: context, builder: (context) => _PersonDialog(today: today));

/// Picks one of [people] (id, name); null when cancelled.
Future<String?> askExistingPerson(BuildContext context, List<(String, String)> people) => showDialog<String>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return SimpleDialog(
          title: Text(l10n.peopleAddExisting),
          children: [
            if (people.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(l10n.peopleNoOthers)),
            for (final (id, name) in people)
              SimpleDialogOption(key: Key('pick-person-$id'), onPressed: () => Navigator.pop(context, id), child: Text(name)),
          ],
        );
      },
    );

class _PersonDialog extends StatefulWidget {
  const _PersonDialog({required this.today});

  final DateTime today;

  @override
  State<_PersonDialog> createState() => _PersonDialogState();
}

class _PersonDialogState extends State<_PersonDialog> {
  static const _diets = [1, 2, 3, 4];
  static const _concerns = [1, 2, 3];
  static const _genders = [1, 2, 3];

  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _diet = <int>{};
  final _health = <int>{};
  DateTime? _born;
  int? _gender;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty && _born != null && _gender != null;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _born ?? DateTime(widget.today.year - 30),
      firstDate: DateTime(1900),
      lastDate: DateTime(widget.today.year, widget.today.month, widget.today.day),
    );
    if (picked != null) setState(() => _born = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return AlertDialog(
      title: Text(l10n.peopleAddPerson),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            key: const Key('person-name'),
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l10n.peopleName),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('person-born'),
            onPressed: _pickDate,
            icon: const Icon(Icons.event),
            label: Text(_born == null ? l10n.peopleBorn : DateFormat.yMMMd(locale).format(_born!)),
          ),
          const SizedBox(height: 12),
          Text(l10n.peopleGender),
          Wrap(spacing: 8, children: [
            for (final g in _genders)
              ChoiceChip(
                key: Key('person-gender-$g'),
                label: Text(l10n.enumsGender('v$g')),
                selected: _gender == g,
                onSelected: (_) => setState(() => _gender = g),
              ),
          ]),
          const SizedBox(height: 12),
          Text(l10n.peopleDiet),
          Wrap(spacing: 8, children: [
            for (final d in _diets)
              FilterChip(
                key: Key('person-diet-$d'),
                label: Text(l10n.enumsDietaryPreference('v$d')),
                selected: _diet.contains(d),
                onSelected: (on) => setState(() => on ? _diet.add(d) : _diet.remove(d)),
              ),
          ]),
          const SizedBox(height: 12),
          Text(l10n.peopleHealth),
          Wrap(spacing: 8, children: [
            for (final c in _concerns)
              FilterChip(
                key: Key('person-health-$c'),
                label: Text(l10n.enumsHealthConcern('v$c')),
                selected: _health.contains(c),
                onSelected: (on) => setState(() => on ? _health.add(c) : _health.remove(c)),
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('person-notes'),
            controller: _notes,
            maxLines: 2,
            decoration: InputDecoration(labelText: l10n.peopleNotes),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('dialog-save'),
          onPressed: _valid
              ? () => Navigator.pop(
                    context,
                    PersonInput(
                      name: _name.text.trim(),
                      dateOfBirth: DateFormat('yyyy-MM-dd').format(_born!),
                      gender: _gender!,
                      dietaryPreferences: _diet.toList()..sort(),
                      healthConcerns: _health.toList()..sort(),
                      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                    ),
                  )
              : null,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
