import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../data/recipes_repository.dart';
import '../providers/recipes_providers.dart';
import '../widgets/recipe_image.dart';

class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(recipeDetailProvider(recipeId));

    return Scaffold(
      appBar: AppBar(title: Text(detail.value?.recipe.name ?? l10n.recipesTitle)),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (d) => d == null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.recipesNotFound)))
            : _DetailBody(detail: d),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail});

  final RecipeDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final quantity = NumberFormat.decimalPattern(locale);
    final r = detail.recipe;
    final mealTypes = r.appropriateForMealTypes.split(',').where((s) => s.isNotEmpty);

    Widget section(String title) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(title, style: theme.textTheme.titleMedium),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (r.imageUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(aspectRatio: 4 / 3, child: RecipeImage(url: r.imageUrl)),
          ),
        const SizedBox(height: 12),
        Text(r.name, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Chip(label: Text('${l10n.recipesType}: ${l10n.enumsRecipeType('v${r.recipeType}')}')),
          Chip(label: Text('${l10n.recipesOrigin}: ${l10n.enumsRecipeOrigin('v${r.origin}')}')),
          if (r.difficultyLevel != null)
            Chip(label: Text('${l10n.recipesDifficulty}: ${l10n.enumsDifficulty('v${r.difficultyLevel}')}')),
          Chip(label: Text('${l10n.recipesSeasonality}: ${l10n.enumsSeason('v${r.seasonality}')}')),
          Chip(label: Text('${l10n.recipesMealsPerCook}: ${r.mealsPerCook}')),
          if (mealTypes.isNotEmpty)
            Chip(
              label: Text('${l10n.recipesAppropriateFor}: '
                  '${mealTypes.map((m) => l10n.enumsMealType('v$m')).join(', ')}'),
            ),
        ]),
        section(l10n.recipesIngredients),
        if (detail.ingredients.isEmpty) Text(l10n.recipesNoIngredients),
        for (final i in detail.ingredients)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('• ${i.name} — ${quantity.format(i.quantity)} ${i.unit}'.trimRight()),
          ),
        section(l10n.recipesSteps),
        if (detail.steps.isEmpty) Text(l10n.recipesNoSteps),
        for (final s in detail.steps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 14, child: Text('${s.stepOrder}')),
            title: Text(s.instruction),
          ),
        section(l10n.ratingsTitle),
        Text(r.averageStars == null
            ? l10n.ratingsNoRatings
            : '★ ${r.averageStars!.toStringAsFixed(1)} · ${l10n.ratingsCount(r.ratingCount)}'),
        if (r.myRatingStars != null) Text('${l10n.ratingsYourRating}: ${'★' * r.myRatingStars!}'),
        for (final rating in detail.ratings)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('★' * rating.stars),
            subtitle: rating.comment == null ? null : Text(rating.comment!),
            trailing: Text(DateFormat.yMd(locale).format(rating.createdAt.toLocal())),
          ),
      ],
    );
  }
}
