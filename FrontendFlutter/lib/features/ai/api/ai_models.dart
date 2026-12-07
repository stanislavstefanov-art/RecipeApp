/// What the server read off a receipt photo. Every field may be missing: the user reviews and completes it.
class ExtractedReceipt {
  const ExtractedReceipt({this.amount, this.currency, this.date, this.merchantName});

  factory ExtractedReceipt.fromJson(Map<String, dynamic> json) => ExtractedReceipt(
        amount: (json['amount'] as num?)?.toDouble(),
        currency: json['currency'] as String?,
        date: json['date'] as String?,
        merchantName: json['merchantName'] as String?,
      );

  final double? amount;
  final String? currency;
  final String? date;
  final String? merchantName;
}

/// The written spending summary for one month.
class ExpenseInsight {
  const ExpenseInsight({required this.summary, required this.keyFindings, required this.recommendations, required this.needsReview});

  factory ExpenseInsight.fromJson(Map<String, dynamic> json) => ExpenseInsight(
        summary: json['summary'] as String? ?? '',
        keyFindings: [for (final v in (json['keyFindings'] as List?) ?? const []) '$v'],
        recommendations: [for (final v in (json['recommendations'] as List?) ?? const []) '$v'],
        needsReview: json['needsReview'] as bool? ?? false,
      );

  final String summary;
  final List<String> keyFindings;
  final List<String> recommendations;
  final bool needsReview;
}
