import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:recipes_flutter/core/api/api_client.dart';
import 'package:recipes_flutter/features/ai/api/ai_api.dart';
import 'package:recipes_flutter/features/recipes/data/recipe_images.dart';

class _MockClient extends Mock implements ApiClient {}

void main() {
  test('the receipt goes up as the "file" part and the answer is read leniently', () async {
    final client = _MockClient();
    when(() => client.postMultipart(any(), field: any(named: 'field'), bytes: any(named: 'bytes'), filename: any(named: 'filename'), contentType: any(named: 'contentType')))
        .thenAnswer((_) async => {'amount': 12.5, 'currency': 'EUR', 'date': '2026-12-01', 'merchantName': 'Lidl', 'items': []});

    final r = await HttpAiApi(client).extractReceipt(PickedImage(bytes: Uint8List.fromList([1]), filename: 'r.jpg', contentType: 'image/jpeg'));

    verify(() => client.postMultipart('/api/expenses/extract-receipt', field: 'file', bytes: [1], filename: 'r.jpg', contentType: 'image/jpeg')).called(1);
    expect((r.amount, r.currency, r.date, r.merchantName), (12.5, 'EUR', '2026-12-01', 'Lidl'));
  });

  test('a receipt with nothing readable still parses', () async {
    final client = _MockClient();
    when(() => client.postMultipart(any(), field: any(named: 'field'), bytes: any(named: 'bytes'), filename: any(named: 'filename'), contentType: any(named: 'contentType')))
        .thenAnswer((_) async => {'amount': null, 'currency': null, 'date': null, 'merchantName': null, 'items': []});

    final r = await HttpAiApi(client).extractReceipt(PickedImage(bytes: Uint8List(1), filename: 'r.jpg', contentType: 'image/jpeg'));

    expect(r.amount, isNull);
  });

  test('insights ask for the month and read the lists', () async {
    final client = _MockClient();
    when(() => client.getJson('/api/expenses/insights', query: {'year': 2026, 'month': 12})).thenAnswer((_) async => {
          'summary': 'You spent more on food.',
          'keyFindings': ['Food up 20%'],
          'recommendations': ['Plan meals'],
          'confidence': 0.8,
          'needsReview': true,
          'notes': null,
        });

    final i = await HttpAiApi(client).expenseInsights(year: 2026, month: 12);

    expect(i.summary, 'You spent more on food.');
    expect(i.keyFindings, ['Food up 20%']);
    expect(i.recommendations, ['Plan meals']);
    expect(i.needsReview, isTrue);
  });
}
