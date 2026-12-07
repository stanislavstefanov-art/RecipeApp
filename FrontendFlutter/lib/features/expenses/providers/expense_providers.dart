import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_providers.dart';
import '../data/expense_outbox.dart';
import '../data/expense_repository.dart';

final expensesProvider =
    StreamProvider<List<ExpenseItem>>((ref) => ref.watch(expenseRepositoryProvider).watchAll());

final expenseRejectedProvider =
    StreamProvider<List<ExpenseCommand>>((ref) => ref.watch(expenseOutboxProvider).watchRejected());
