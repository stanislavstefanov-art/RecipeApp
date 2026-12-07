import '../../../core/api/api_client.dart';
import '../../recipes/data/recipe_images.dart';
import 'ai_models.dart';

/// The server-side AI features. Every call is online only and made only when the user taps for it: the server spends
/// the owner's Anthropic tokens on each one.
abstract interface class AiApi {
  Future<ExtractedReceipt> extractReceipt(PickedImage image);

  Future<ExpenseInsight> expenseInsights({required int year, required int month});
}

class HttpAiApi implements AiApi {
  HttpAiApi(this._client);

  final ApiClient _client;

  @override
  Future<ExtractedReceipt> extractReceipt(PickedImage image) async {
    final json = await _client.postMultipart(
      '/api/expenses/extract-receipt',
      field: 'file',
      bytes: image.bytes,
      filename: image.filename,
      contentType: image.contentType,
    );
    return ExtractedReceipt.fromJson(json as Map<String, dynamic>);
  }

  @override
  Future<ExpenseInsight> expenseInsights({required int year, required int month}) async {
    final json = await _client.getJson('/api/expenses/insights', query: {'year': year, 'month': month});
    return ExpenseInsight.fromJson(json as Map<String, dynamic>);
  }
}
