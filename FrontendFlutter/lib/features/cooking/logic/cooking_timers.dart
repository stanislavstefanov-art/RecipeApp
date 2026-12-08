import 'dart:async';

import 'package:flutter/foundation.dart';

/// The times a step's text mentions ("simmer for 10 minutes", "15-20 мин", "1.5 hours"), in the order they appear,
/// without repeats, at most three. A range gives its upper end (better a little long than undercooked).
List<Duration> durationsIn(String text) {
  final found = <Duration>[];
  for (final m in _duration.allMatches(text)) {
    final amount = double.parse((m.group(2) ?? m.group(1)!).replaceAll(',', '.'));
    final unit = m.group(3)!.toLowerCase();
    final seconds = switch (unit) {
      'секунди' || 'секунда' || 'сек' || 'seconds' || 'second' || 'secs' || 'sec' => amount,
      'часа' || 'часове' || 'час' || 'ч' || 'hours' || 'hour' || 'hrs' || 'hr' => amount * 3600,
      _ => amount * 60,
    };
    final d = Duration(seconds: seconds.round());
    if (d > Duration.zero && !found.contains(d)) found.add(d);
    if (found.length == 3) break;
  }
  return found;
}

// A number (or a range) then a unit; the unit must not be glued to a longer word, and the number not to a letter or
// another digit. `\b` is ASCII-only in Dart, so Cyrillic is handled with lookarounds.
final _duration = RegExp(
  r'(?<![\p{L}\d.,])(\d+(?:[.,]\d+)?)(?:\s*[-–]\s*(\d+(?:[.,]\d+)?))?\s*'
  r'(секунди|секунда|сек|часове|часа|час|ч|минути|минута|мин|seconds?|secs?|sec|hours?|hrs?|hr|minutes?|mins?|min)\.?(?![\p{L}])',
  caseSensitive: false,
  unicode: true,
);

/// One countdown. [label] is what it is for ("10 min"); [done] is set once it ran out.
class CookingTimer {
  const CookingTimer({required this.id, required this.label, required this.total, required this.endsAt, this.done = false});

  final int id;
  final String label;
  final Duration total;
  final DateTime endsAt;
  final bool done;

  CookingTimer finished() => CookingTimer(id: id, label: label, total: total, endsAt: endsAt, done: true);
}

/// Several countdowns at once. They end by the clock (so a locked screen cannot make them late), and [onFinished] is
/// called once for each as it ends. Nothing here makes a sound: that is up to the caller.
class CookingTimers extends ChangeNotifier {
  CookingTimers({DateTime Function()? clock, this.autoTick = true}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// Tests turn this off and call [tick] themselves.
  final bool autoTick;

  void Function(CookingTimer timer)? onFinished;

  final List<CookingTimer> _timers = [];
  Timer? _ticker;
  int _nextId = 1;

  List<CookingTimer> get timers => List.unmodifiable(_timers);

  bool get hasRunning => _timers.any((t) => !t.done);

  Duration remaining(CookingTimer t) {
    final left = t.endsAt.difference(_clock());
    return left.isNegative || t.done ? Duration.zero : left;
  }

  int start(String label, Duration duration) {
    final timer = CookingTimer(id: _nextId++, label: label, total: duration, endsAt: _clock().add(duration));
    _timers.add(timer);
    if (autoTick) _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => tick());
    notifyListeners();
    return timer.id;
  }

  /// Stops a running timer, or clears a finished one.
  void cancel(int id) {
    _timers.removeWhere((t) => t.id == id);
    _stopTickerIfIdle();
    notifyListeners();
  }

  /// Marks the timers that ran out and tells the listeners the countdowns moved.
  void tick() {
    final now = _clock();
    final ended = <CookingTimer>[];
    for (var i = 0; i < _timers.length; i++) {
      final t = _timers[i];
      if (!t.done && !t.endsAt.isAfter(now)) {
        _timers[i] = t.finished();
        ended.add(_timers[i]);
      }
    }
    _stopTickerIfIdle();
    notifyListeners();
    for (final t in ended) {
      onFinished?.call(t);
    }
  }

  void _stopTickerIfIdle() {
    if (!hasRunning) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
