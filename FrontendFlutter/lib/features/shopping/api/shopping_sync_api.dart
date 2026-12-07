import '../../../core/api/api_client.dart';
import 'shopping_dto.dart';

class ShoppingSyncApi {
  ShoppingSyncApi(this._client);

  final ApiClient _client;

  Future<ShoppingSyncPage> fetch({DateTime? changedSince, List<String> ids = const []}) async {
    final json = await _client.getJson('/api/shopping-lists/sync', query: {
      if (changedSince != null) 'changedSince': changedSince.toUtc().toIso8601String(),
      if (ids.isNotEmpty) 'ids': ids,
    });
    return ShoppingSyncPage.fromJson(json as Map<String, dynamic>);
  }
}
