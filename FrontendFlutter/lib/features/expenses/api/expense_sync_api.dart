import '../../../core/api/api_client.dart';
import 'expense_dto.dart';

class ExpenseSyncApi {
  ExpenseSyncApi(this._client);

  final ApiClient _client;

  Future<ExpenseSyncPage> fetch({DateTime? changedSince, List<String> ids = const []}) async {
    final json = await _client.getJson('/api/expenses/sync', query: {
      if (changedSince != null) 'changedSince': changedSince.toUtc().toIso8601String(),
      if (ids.isNotEmpty) 'ids': ids,
    });
    return ExpenseSyncPage.fromJson(json as Map<String, dynamic>);
  }
}
