import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../api/ai_api.dart';
import '../api/ai_models.dart';

/// Asks the server for substitutes for [ingredient] (one call, made when this opens) and lists them with the reason.
/// Returns the name the user chose to use, or null.
Future<String?> showSubstitutions(BuildContext context, AiApi api, {required String ingredient, String? recipeName}) =>
    showDialog<String>(
      context: context,
      builder: (context) => FutureBuilder<SubstitutionSuggestion>(
        future: api.suggestSubstitutions(ingredient: ingredient, recipeContext: recipeName),
        builder: (context, snapshot) {
          final l10n = AppLocalizations.of(context);
          final Widget body;
          if (snapshot.hasError) {
            body = Text(errorMessage(l10n, snapshot.error!), key: const Key('substitutes-error'));
          } else if (!snapshot.hasData) {
            body = const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
          } else if (snapshot.data!.substitutes.isEmpty) {
            body = Text(l10n.substituteNone);
          } else {
            body = SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final s in snapshot.data!.substitutes)
                  ListTile(
                    key: Key('substitute-${s.name}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.name),
                    subtitle: Text([s.reason, if (s.quantityAdjustment != null) s.quantityAdjustment!].join('\n')),
                    trailing: TextButton(
                      key: Key('substitute-use-${s.name}'),
                      onPressed: () => Navigator.pop(context, s.name),
                      child: Text(l10n.substituteUse),
                    ),
                  ),
              ]),
            );
          }
          return AlertDialog(
            title: Text(l10n.substituteTitle(ingredient)),
            content: body,
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
          );
        },
      ),
    );
