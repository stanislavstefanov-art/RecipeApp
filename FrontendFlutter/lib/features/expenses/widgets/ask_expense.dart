import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/db/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../logic/expense_report.dart';

const expenseCurrencies = ['EUR', 'BGN', 'USD', 'GBP'];

typedef ExpenseInput = ({
  int amountCents,
  String currency,
  DateTime date,
  int category,
  String description,
  HouseholdRow household,
});

/// "Add an expense": amount, currency, day (never in the future), category, note and, when the user has more than one
/// household, which one. [categoryLocked] fixes the category (a shopping purchase is always food) and [title] renames the
/// dialog. Returns null when the user backs out.
Future<ExpenseInput?> askExpense(
  BuildContext context, {
  required List<HouseholdRow> households,
  DateTime? today,
  String? title,
  bool categoryLocked = false,
  String? initialDescription,
  String? initialAmount,
  String? initialCurrency,
  DateTime? initialDate,
}) =>
    showDialog<ExpenseInput>(
      context: context,
      builder: (context) => _ExpenseDialog(
        households: households,
        today: today ?? DateTime.now(),
        title: title,
        categoryLocked: categoryLocked,
        initialDescription: initialDescription,
        initialAmount: initialAmount,
        initialCurrency: initialCurrency,
        initialDate: initialDate,
      ),
    );

class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog({
    required this.households,
    required this.today,
    this.title,
    this.categoryLocked = false,
    this.initialDescription,
    this.initialAmount,
    this.initialCurrency,
    this.initialDate,
  });

  final List<HouseholdRow> households;
  final DateTime today;
  final String? title;
  final bool categoryLocked;
  final String? initialDescription;
  final String? initialAmount;
  final String? initialCurrency;
  final DateTime? initialDate;

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount = TextEditingController(text: widget.initialAmount);
  late final TextEditingController _description = TextEditingController(text: widget.initialDescription);
  late String _currency = expenseCurrencies.contains(widget.initialCurrency) ? widget.initialCurrency! : expenseCurrencies.first;
  int _category = 1;
  late DateTime _date = _clampDate(widget.initialDate ?? widget.today);
  late HouseholdRow _household = widget.households.first;

  DateTime _clampDate(DateTime d) {
    final last = DateTime(widget.today.year, widget.today.month, widget.today.day);
    final day = DateTime(d.year, d.month, d.day);
    return day.isAfter(last) ? last : day;
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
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
      title: Text(widget.title ?? l10n.expenseAdd),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextFormField(
                  key: const Key('expense-amount'),
                  controller: _amount,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: l10n.expenseAmount),
                  validator: (v) => parseAmountToCents(v) == null ? l10n.validationNumber : null,
                ),
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                key: const Key('expense-currency'),
                value: _currency,
                items: [for (final c in expenseCurrencies) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => setState(() => _currency = v!),
              ),
            ]),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('expense-date'),
              onPressed: _pickDate,
              icon: const Icon(Icons.event),
              label: Text(DateFormat.yMMMd(locale).format(_date)),
            ),
            if (!widget.categoryLocked)
              DropdownButtonFormField<int>(
                key: const Key('expense-category'),
                initialValue: _category,
                decoration: InputDecoration(labelText: l10n.expenseCategory),
                items: [
                  for (final v in [1, 2, 3, 4, 5, 6, 7])
                    DropdownMenuItem(value: v, child: Text(l10n.enumsExpenseCategory('v$v'))),
                ],
                onChanged: (v) => setState(() => _category = v!),
              ),
            TextFormField(
              key: const Key('expense-description'),
              controller: _description,
              maxLength: 500,
              decoration: InputDecoration(labelText: l10n.expenseDescription),
            ),
            if (widget.households.length > 1)
              DropdownButtonFormField<HouseholdRow>(
                key: const Key('expense-household'),
                initialValue: _household,
                decoration: InputDecoration(labelText: l10n.expenseHousehold),
                items: [for (final h in widget.households) DropdownMenuItem(value: h, child: Text(h.name))],
                onChanged: (v) => setState(() => _household = v!),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('expense-save'),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, (
              amountCents: parseAmountToCents(_amount.text)!,
              currency: _currency,
              date: _date,
              category: widget.categoryLocked ? 1 : _category,
              description: _description.text,
              household: _household,
            ));
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
