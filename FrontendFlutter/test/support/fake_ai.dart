import 'package:recipes_flutter/features/ai/api/ai_api.dart';
import 'package:recipes_flutter/features/ai/api/ai_models.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_images.dart';

/// Stands in for the server's AI features: answers from a script, records the calls, never touches the network.
class FakeAiApi implements AiApi {
  ExtractedReceipt? receipt;
  ExpenseInsight? insight;
  Object? error;
  int receiptCalls = 0;
  int insightCalls = 0;

  @override
  Future<ExtractedReceipt> extractReceipt(PickedImage image) async {
    receiptCalls++;
    if (error != null) throw error!;
    return receipt ?? const ExtractedReceipt();
  }

  @override
  Future<ExpenseInsight> expenseInsights({required int year, required int month}) async {
    insightCalls++;
    if (error != null) throw error!;
    return insight!;
  }
}
