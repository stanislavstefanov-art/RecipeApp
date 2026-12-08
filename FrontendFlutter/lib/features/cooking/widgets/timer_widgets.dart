import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../logic/cooking_timers.dart';

/// "10 min", "90 s", "1 h 30 min".
String durationLabel(AppLocalizations l10n, Duration d) {
  if (d.inSeconds < 60) return l10n.cookTimerSeconds(d.inSeconds);
  final minutes = (d.inSeconds / 60).round();
  return l10n.cookTimerMinutes(minutes);
}

String clockText(Duration d) {
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Asks how long: a few usual times or any number of minutes. Null when dismissed.
Future<Duration?> askTimer(BuildContext context) => showModalBottomSheet<Duration>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _TimerSheet(),
    );

class _TimerSheet extends StatefulWidget {
  const _TimerSheet();

  @override
  State<_TimerSheet> createState() => _TimerSheetState();
}

class _TimerSheetState extends State<_TimerSheet> {
  final _minutes = TextEditingController();

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  int? get _value {
    final v = int.tryParse(_minutes.text.trim());
    return v != null && v >= 1 && v <= 600 ? v : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.cookTimer, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in const [1, 5, 10, 15, 30, 45])
              ActionChip(
                key: Key('timer-preset-$m'),
                label: Text(l10n.cookTimerMinutes(m)),
                onPressed: () => Navigator.pop(context, Duration(minutes: m)),
              ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextField(
                key: const Key('timer-custom'),
                controller: _minutes,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.cookTimerCustom),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              key: const Key('timer-start'),
              onPressed: _value == null ? null : () => Navigator.pop(context, Duration(minutes: _value!)),
              child: Text(l10n.cookTimerStart),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// The running countdowns as chips; a finished one turns red and stays until it is dismissed.
class TimerChips extends StatelessWidget {
  const TimerChips({super.key, required this.timers});

  final CookingTimers timers;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: timers,
      builder: (context, _) {
        if (timers.timers.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
            for (final t in timers.timers)
              InputChip(
                key: Key('timer-${t.id}'),
                avatar: Icon(t.done ? Icons.alarm_on : Icons.timer_outlined, color: t.done ? scheme.onError : null),
                label: Text('${t.label} · ${clockText(timers.remaining(t))}'),
                backgroundColor: t.done ? scheme.error : null,
                labelStyle: t.done ? TextStyle(color: scheme.onError) : null,
                deleteIcon: const Icon(Icons.close, size: 18),
                deleteIconColor: t.done ? scheme.onError : null,
                onDeleted: () => timers.cancel(t.id),
              ),
          ]),
        );
      },
    );
  }
}
