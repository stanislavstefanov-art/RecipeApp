import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../data/expense_outbox.dart';
import '../data/expense_repository.dart';
import '../logic/expense_report.dart';
import '../providers/expense_providers.dart';
import '../widgets/ask_expense.dart';

/// The household's expenses: a month at a time, with the totals per currency and category worked out on the phone, so it
/// all works offline. New expenses are recorded here and sync later.
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  late DateTime _month = DateTime(widget._clock().year, widget._clock().month);

  void _shift(int months) => setState(() => _month = DateTime(_month.year, _month.month + months));

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(expenseRepositoryProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    final households = [for (final h in await ref.read(referenceRepositoryProvider).households()) h.household];
    if (!mounted) return;
    if (households.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.expenseNeedsHousehold)));
      return;
    }
    final input = await askExpense(context, households: households, today: widget._clock());
    if (input == null) return;
    final d = input.date;
    await repo.log(
      householdId: input.household.id,
      amountCents: input.amountCents,
      currency: input.currency,
      expenseDate: '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      category: input.category,
      description: input.description,
    );
    scheduler.noteEdit();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final all = ref.watch(expensesProvider);
    final rejected = ref.watch(expenseRejectedProvider).value ?? const <ExpenseCommand>[];
    final money = NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 2);
    final prefix = '${_month.year.toString().padLeft(4, '0')}-${_month.month.toString().padLeft(2, '0')}-';

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.expensesTitle),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/settings')),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add-expense-fab'),
        tooltip: l10n.expenseAdd,
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        const SyncStatusLine(),
        if (rejected.isNotEmpty)
          Card(
            key: const Key('expenses-rejected'),
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.expensesRejectedTitle, style: theme.textTheme.titleSmall),
                for (final c in rejected)
                  Row(children: [
                    Expanded(child: Text(c.errorMessage ?? '', style: theme.textTheme.bodySmall)),
                    TextButton(
                      key: Key('expense-dismiss-${c.id}'),
                      onPressed: () => ref.read(expenseRepositoryProvider).dismiss(c),
                      child: Text(l10n.shoppingDismiss),
                    ),
                  ]),
              ]),
            ),
          ),
        Row(children: [
          IconButton(
            key: const Key('month-previous'),
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _shift(-1),
          ),
          Expanded(
            child: Text(
              DateFormat.yMMMM(locale).format(_month),
              key: const Key('month-label'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
          IconButton(key: const Key('month-next'), icon: const Icon(Icons.chevron_right), onPressed: () => _shift(1)),
        ]),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.read(syncControllerProvider.notifier).sync(manual: true),
            child: all.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
              data: (items) {
                final month = [for (final i in items) if (i.expense.expenseDate.startsWith(prefix)) i];
                final report = monthlyReport(
                  [
                    for (final i in month)
                      ExpenseLine(
                        amountCents: i.expense.amountCents,
                        currency: i.expense.currency,
                        category: i.expense.category,
                        date: i.expense.expenseDate,
                      ),
                  ],
                  year: _month.year,
                  month: _month.month,
                );
                if (month.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(32),
                    children: [Text(l10n.expensesNone, textAlign: TextAlign.center)],
                  );
                }
                return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                  for (final t in report)
                    Card(
                      key: Key('total-${t.currency}'),
                      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${l10n.expensesTotal}: ${money.format(t.totalCents / 100)} ${t.currency}',
                              style: theme.textTheme.titleMedium),
                          const SizedBox(height: 4),
                          for (final c in t.byCategory.entries)
                            Text('${l10n.enumsExpenseCategory('v${c.key}')}: ${money.format(c.value / 100)}',
                                style: theme.textTheme.bodySmall),
                        ]),
                      ),
                    ),
                  for (final i in month)
                    ListTile(
                      key: Key('expense-${i.expense.id}'),
                      leading: Icon(switch (i.state) {
                        ExpenseState.synced => Icons.receipt_long_outlined,
                        ExpenseState.waiting => Icons.schedule,
                        ExpenseState.refused => Icons.error_outline,
                      }, color: i.state == ExpenseState.refused ? theme.colorScheme.error : null),
                      title: Text(i.expense.description.isEmpty
                          ? l10n.enumsExpenseCategory('v${i.expense.category}')
                          : i.expense.description),
                      subtitle: Text([
                        DateFormat.MMMd(locale).format(DateTime.parse(i.expense.expenseDate)),
                        l10n.enumsExpenseCategory('v${i.expense.category}'),
                        if (i.state == ExpenseState.waiting) l10n.historyWaiting,
                      ].join(' · ')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${money.format(i.expense.amountCents / 100)} ${i.expense.currency}'),
                        if (i.state == ExpenseState.refused)
                          TextButton(
                            key: Key('expense-dismiss-${i.expense.id}'),
                            onPressed: () => ref.read(expenseRepositoryProvider).dismiss(i.command!),
                            child: Text(l10n.shoppingDismiss),
                          )
                        else
                          IconButton(
                            key: Key('expense-delete-${i.expense.id}'),
                            icon: const Icon(Icons.delete_outline),
                            tooltip: l10n.editRemove,
                            onPressed: () async {
                              final repo = ref.read(expenseRepositoryProvider);
                              final scheduler = ref.read(editSyncSchedulerProvider);
                              await repo.delete(i.expense.id);
                              scheduler.noteEdit();
                            },
                          ),
                      ]),
                    ),
                ]);
              },
            ),
          ),
        ),
      ]),
    );
  }
}
