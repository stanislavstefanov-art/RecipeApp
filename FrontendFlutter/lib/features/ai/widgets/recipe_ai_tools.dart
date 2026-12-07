import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../api/ai_api.dart';
import '../api/ai_models.dart';

/// The menu of read-only AI tools for one recipe. Each tool is one server call, made only when chosen. They work on the
/// copy on the server, so a recipe that has not synced yet answers "not found".
Future<void> showRecipeAiTools(BuildContext context, AiApi api, {required String recipeId, int? defaultServings}) async {
  final l10n = AppLocalizations.of(context);
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          key: const Key('ai-critique'),
          leading: const Icon(Icons.rate_review_outlined),
          title: Text(l10n.aiCritique),
          onTap: () => Navigator.pop(context, 'critique'),
        ),
        ListTile(
          key: const Key('ai-nutrition'),
          leading: const Icon(Icons.monitor_heart_outlined),
          title: Text(l10n.aiNutrition),
          onTap: () => Navigator.pop(context, 'nutrition'),
        ),
        ListTile(
          key: const Key('ai-scale'),
          leading: const Icon(Icons.balance_outlined),
          title: Text(l10n.aiScale),
          onTap: () => Navigator.pop(context, 'scale'),
        ),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case 'critique':
      await _result<RecipeCritique>(context, l10n.aiCritique, api.critique(recipeId), (c) => [
            Text(c.summary, key: const Key('critique-summary')),
            for (final d in c.dimensions) ...[
              const SizedBox(height: 10),
              Text('${d.dimension}: ${d.rating}/5', style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(d.rationale),
              for (final s in d.suggestions) Text('• $s'),
            ],
            if (c.needsReview) ...[const SizedBox(height: 10), Text(l10n.insightsNeedsReview)],
          ]);
    case 'nutrition':
      final f = NumberFormat('#,##0.#', Localizations.localeOf(context).toLanguageTag());
      await _result<RecipeNutrition>(context, l10n.aiNutrition, api.nutrition(recipeId), (n) => [
            Text('${l10n.aiCalories}: ${f.format(n.calories)}', key: const Key('nutrition-calories')),
            Text('${l10n.aiProtein}: ${f.format(n.proteinG)} g'),
            Text('${l10n.aiCarbs}: ${f.format(n.carbG)} g'),
            Text('${l10n.aiFat}: ${f.format(n.fatG)} g'),
            Text('${l10n.aiFiber}: ${f.format(n.fiberG)} g'),
          ]);
    case 'scale':
      final target = await _askServings(context, defaultServings);
      if (target == null || !context.mounted) return;
      await _result<ScaledRecipe>(
        context,
        l10n.aiScale,
        api.scale(recipeId, from: target.$1, to: target.$2),
        (s) => [
          Text(l10n.aiScaledFor(s.toServings)),
          for (final i in s.ingredients) Text('• ${NumberFormat('#,##0.##').format(i.quantity)} ${i.unit} ${i.name}'.replaceAll('  ', ' ')),
        ],
      );
  }
}

Future<(int, int)?> _askServings(BuildContext context, int? defaultFrom) {
  final l10n = AppLocalizations.of(context);
  final from = TextEditingController(text: '${defaultFrom ?? 2}');
  final to = TextEditingController(text: '${(defaultFrom ?? 2) * 2}');
  return showDialog<(int, int)>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.aiScale),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          key: const Key('scale-from'),
          controller: from,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: l10n.aiServingsFrom),
        ),
        TextField(
          key: const Key('scale-to'),
          controller: to,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: l10n.aiServingsTo),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const Key('scale-go'),
          onPressed: () {
            final f = int.tryParse(from.text.trim());
            final t = int.tryParse(to.text.trim());
            if (f != null && t != null && f > 0 && t > 0) Navigator.pop(context, (f, t));
          },
          child: Text(l10n.aiScaleGo),
        ),
      ],
    ),
  );
}

Future<void> _result<T>(BuildContext context, String title, Future<T> call, List<Widget> Function(T) build) {
  call.ignore(); // the dialog shows the error; without this a fast failure is reported as unhandled before it listens
  return showDialog<void>(
      context: context,
      builder: (context) => FutureBuilder<T>(
        future: call,
        builder: (context, snapshot) {
          final l10n = AppLocalizations.of(context);
          final Widget body;
          if (snapshot.hasError) {
            body = Text(errorMessage(l10n, snapshot.error!), key: const Key('ai-error'));
          } else if (!snapshot.hasData) {
            body = const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
          } else {
            body = SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: build(snapshot.data as T)),
            );
          }
          return AlertDialog(
            title: Text(title),
            content: body,
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
          );
        },
      ),
    );
}
