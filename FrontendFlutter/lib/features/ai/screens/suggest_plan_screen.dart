import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/sync/sync_providers.dart';
import '../../recipes/providers/recipes_providers.dart';
import '../api/ai_models.dart';
import '../providers/ai_providers.dart';

/// Ask the server for a meal plan, look it over, and only then create it. Online only; one server call per tap.
/// Nothing exists until "Create this plan"; the new plan then arrives like any other through a sync.
class SuggestPlanScreen extends ConsumerStatefulWidget {
  const SuggestPlanScreen({super.key, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  @override
  ConsumerState<SuggestPlanScreen> createState() => _SuggestPlanScreenState();
}

class _SuggestPlanScreenState extends ConsumerState<SuggestPlanScreen> {
  final _name = TextEditingController();
  final _notes = TextEditingController();
  int _days = 7;
  late DateTime _start = DateTime(widget._clock().year, widget._clock().month, widget._clock().day);
  final Set<int> _mealTypes = {2, 3};
  PlanSuggestMode _mode = PlanSuggestMode.single;
  bool _busy = false;
  String? _error;
  PlanSuggestion? _suggestion;
  WorkflowRun? _workflow;
  Map<String, String> _recipeNames = const {};
  String? _householdId;

  // Quick-suggestion options.
  String _source = 'all';
  String _origin = 'all';
  final _priority = <String>[];
  final _priorityField = TextEditingController();
  List<(String, String)> _people = const [];

  /// Meal type -> people left out of it.
  final _excluded = <int, Set<String>>{};

  @override
  void initState() {
    super.initState();
    Future(() async {
      final households = await ref.read(referenceRepositoryProvider).households();
      if (!mounted || households.isEmpty) return;
      setState(() => _people = [for (final p in households.first.people) (p.id, p.name)]);
    });
  }

  void _addPriority() {
    final v = _priorityField.text.trim();
    if (v.isNotEmpty && !_priority.any((p) => p.toLowerCase() == v.toLowerCase())) _priority.add(v);
    _priorityField.clear();
    setState(() {});
  }

  PlanOptions _options(List<int> types) => PlanOptions(
        source: _source,
        origin: _origin,
        priorityIngredients: List.of(_priority),
        personsPerMealType: {
          for (final t in types)
            if ((_excluded[t] ?? const <String>{}).isNotEmpty)
              t: [for (final p in _people) if (!_excluded[t]!.contains(p.$1)) p.$1],
        },
      );

  @override
  void dispose() {
    _priorityField.dispose();
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickStart() async {
    final today = widget._clock();
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null) setState(() => _start = picked);
  }

  Future<void> _run(Future<void> Function() call) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await call();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _suggest() async {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(aiApiProvider);
    final households = await ref.read(referenceRepositoryProvider).households();
    final names = {for (final r in await ref.read(recipesRepositoryProvider).watchAll().first) r.recipe.id: r.recipe.name};
    if (!mounted) return;
    if (households.isEmpty) {
      setState(() => _error = l10n.suggestNeedsHousehold);
      return;
    }
    final household = households.first.household.id;
    final typed = _name.text.trim();
    final request = (
      name: typed.isEmpty ? l10n.suggestTitle : typed,
      householdId: household,
      startDate: _date(_start),
      days: _days,
      mealTypes: _mealTypes.toList()..sort(),
    );
    await _run(() async {
      setState(() {
        _suggestion = null;
        _workflow = null;
      });
      if (_mode == PlanSuggestMode.reviewed) {
        final run = await api.runWorkflow(request);
        if (mounted) {
          setState(() {
            _workflow = run;
            _suggestion = run.draft;
          });
        }
      } else {
        final single = _mode == PlanSuggestMode.single;
        final s = await api.suggestPlan(request,
            multiAgent: _mode == PlanSuggestMode.multiAgent, options: single ? _options(request.mealTypes) : null);
        if (mounted) setState(() => _suggestion = s);
      }
      _recipeNames = names;
      _householdId = household;
    });
  }

  Future<void> _accept() async {
    final api = ref.read(aiApiProvider);
    final sync = ref.read(syncControllerProvider.notifier);
    final draft = _suggestion!;
    final household = _householdId!;
    final typed = _name.text.trim();
    final name = typed.isEmpty ? (draft.name.isEmpty ? AppLocalizations.of(context).suggestTitle : draft.name) : typed;
    final days = _days;
    final types = _mealTypes.toList()..sort();
    await _run(() async {
      var finalPlan = draft;
      if (_workflow != null) {
        finalPlan = await api.approveWorkflow(
          sessionId: _workflow!.sessionId,
          draft: draft,
          days: days,
          mealTypes: types,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        );
      }
      await api.acceptPlan(name: name, householdId: household, suggestion: finalPlan);
      await sync.sync(manual: true);
      if (mounted) context.go('/plans');
    });
  }

  List<Widget> _optionWidgets(AppLocalizations l10n, ThemeData theme) => [
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const Key('suggest-source'),
          initialValue: _source,
          decoration: InputDecoration(labelText: l10n.suggestSource),
          items: [
            DropdownMenuItem(value: 'all', child: Text(l10n.suggestSourceAll)),
            DropdownMenuItem(value: 'manual', child: Text(l10n.suggestSourceManual)),
            DropdownMenuItem(value: 'imported', child: Text(l10n.suggestSourceImported)),
          ],
          onChanged: (v) => setState(() => _source = v ?? 'all'),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: const Key('suggest-origin'),
          initialValue: _origin,
          decoration: InputDecoration(labelText: l10n.suggestOrigin),
          items: [
            DropdownMenuItem(value: 'all', child: Text(l10n.suggestOriginAll)),
            DropdownMenuItem(value: 'home', child: Text(l10n.enumsRecipeOrigin('v1'))),
            DropdownMenuItem(value: 'borrowed', child: Text(l10n.enumsRecipeOrigin('v2'))),
          ],
          onChanged: (v) => setState(() => _origin = v ?? 'all'),
        ),
        const SizedBox(height: 8),
        Text(l10n.suggestPriority, style: theme.textTheme.titleSmall),
        Text(l10n.suggestPriorityHint, style: theme.textTheme.bodySmall),
        Row(children: [
          Expanded(
            child: TextField(
              key: const Key('suggest-priority'),
              controller: _priorityField,
              onSubmitted: (_) => _addPriority(),
            ),
          ),
          IconButton(key: const Key('suggest-priority-add'), icon: const Icon(Icons.add), onPressed: _addPriority),
        ]),
        Wrap(spacing: 8, children: [
          for (final p in _priority)
            InputChip(
              key: Key('priority-$p'),
              label: Text(p),
              onDeleted: () => setState(() => _priority.remove(p)),
            ),
        ]),
        if (_people.length > 1)
          for (final t in (_mealTypes.toList()..sort())) ...[
            const SizedBox(height: 8),
            Text(l10n.suggestWho(l10n.enumsMealType('v$t')), style: theme.textTheme.titleSmall),
            Wrap(spacing: 8, children: [
              for (final p in _people)
                FilterChip(
                  key: Key('who-$t-${p.$1}'),
                  label: Text(p.$2),
                  selected: !(_excluded[t]?.contains(p.$1) ?? false),
                  onSelected: (on) => setState(() {
                    final set = _excluded.putIfAbsent(t, () => <String>{});
                    on ? set.remove(p.$1) : set.add(p.$1);
                  }),
                ),
            ]),
          ],
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final suggestion = _suggestion;
    final blocked = _workflow?.blockedReason;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.suggestTitle),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/plans')),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          key: const Key('suggest-name'),
          controller: _name,
          decoration: InputDecoration(labelText: l10n.suggestName),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Text(l10n.suggestDays),
          Expanded(
            child: Slider(
              key: const Key('suggest-days'),
              value: _days.toDouble(),
              min: 1,
              max: 14,
              divisions: 13,
              label: '$_days',
              onChanged: (v) => setState(() => _days = v.round()),
            ),
          ),
          Text('$_days', key: const Key('suggest-days-value')),
        ]),
        OutlinedButton.icon(
          key: const Key('suggest-start'),
          onPressed: _pickStart,
          icon: const Icon(Icons.event),
          label: Text('${l10n.suggestStart}: ${DateFormat.yMMMd(locale).format(_start)}'),
        ),
        const SizedBox(height: 8),
        Text(l10n.suggestMeals, style: theme.textTheme.titleSmall),
        Wrap(spacing: 8, children: [
          for (final t in [1, 2, 3, 4])
            FilterChip(
              key: Key('suggest-meal-$t'),
              label: Text(l10n.enumsMealType('v$t')),
              selected: _mealTypes.contains(t),
              onSelected: (on) => setState(() => on ? _mealTypes.add(t) : _mealTypes.remove(t)),
            ),
        ]),
        const SizedBox(height: 8),
        SegmentedButton<PlanSuggestMode>(
          key: const Key('suggest-mode'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: PlanSuggestMode.single, label: Text(l10n.suggestModeSingle)),
            ButtonSegment(value: PlanSuggestMode.multiAgent, label: Text(l10n.suggestModeMulti)),
            ButtonSegment(value: PlanSuggestMode.reviewed, label: Text(l10n.suggestModeReviewed)),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        if (_mode == PlanSuggestMode.single) ..._optionWidgets(l10n, theme),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('suggest-go'),
          onPressed: (_busy || _mealTypes.isEmpty) ? null : _suggest,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome_outlined),
          label: Text(l10n.suggestGo),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, key: const Key('suggest-error'))),
        if (blocked != null && blocked.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(l10n.suggestBlocked(blocked), key: const Key('suggest-blocked'))),
        if (_workflow != null && _workflow!.gates.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(l10n.suggestChecks, style: theme.textTheme.titleSmall),
          for (final g in _workflow!.gates) Text('${g.passed ? '✓' : '✗'} ${g.message}'),
        ],
        if (suggestion != null) ...[
          const SizedBox(height: 16),
          if (suggestion.meals.isEmpty)
            Text(l10n.suggestNone, key: const Key('suggest-none'))
          else ...[
            if (suggestion.needsReview) Text(l10n.insightsNeedsReview, style: theme.textTheme.bodySmall),
            if (suggestion.notes != null && suggestion.notes!.isNotEmpty) Text(suggestion.notes!, style: theme.textTheme.bodySmall),
            for (final m in suggestion.meals)
              ListTile(
                key: Key('suggested-${m.date}-${m.mealType}-${m.recipeId}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(_recipeNames[m.recipeId] ?? l10n.suggestUnknownRecipe),
                subtitle: Text('${DateFormat.MMMEd(locale).format(DateTime.parse(m.date))} · ${l10n.enumsMealType('v${m.mealType}')}'),
              ),
            if (_workflow != null)
              TextField(
                key: const Key('suggest-notes'),
                controller: _notes,
                decoration: InputDecoration(labelText: l10n.suggestNotes),
              ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('suggest-accept'),
              onPressed: _busy ? null : _accept,
              child: Text(_workflow != null ? l10n.suggestApprove : l10n.suggestAccept),
            ),
          ],
        ],
      ]),
    );
  }
}
