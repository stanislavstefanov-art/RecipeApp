import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../meal_plans/data/meal_plan_repository.dart';

/// One quarter of the plate: a daily area with its name and one short line.
class PlateQuarter {
  const PlateQuarter({required this.key, required this.style, required this.label, required this.line, required this.onTap});

  final Key key;
  final AreaStyle style;
  final String label;
  final String line;
  final VoidCallback onTap;
}

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

/// The home screen's centrepiece (FL-17 "Plate"): the four daily areas as the quarters of one round plate, today's Cook
/// button in the middle. [quarters] go top-left, top-right, bottom-left, bottom-right.
class HomePlate extends StatelessWidget {
  const HomePlate({super.key, required this.quarters, required this.centre});

  final List<PlateQuarter> quarters;
  final Widget centre;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    assert(quarters.length == 4);
    return LayoutBuilder(builder: (context, constraints) {
      final size = math.min(constraints.maxWidth, 400.0);
      final q = (size - _gap) / 2;
      final disc = size * 0.29;
      Widget at(double left, double top, int i) => Positioned(
            left: left,
            top: top,
            width: q,
            height: q,
            child: _QuarterTile(quarter: quarters[i], corner: _Corner.values[i], size: q),
          );
      return Center(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(children: [
            at(0, 0, 0),
            at(q + _gap, 0, 1),
            at(0, q + _gap, 2),
            at(q + _gap, q + _gap, 3),
            Center(child: SizedBox(width: disc, height: disc, child: centre)),
          ]),
        ),
      );
    });
  }
}

class _QuarterTile extends StatelessWidget {
  const _QuarterTile({required this.quarter, required this.corner, required this.size});

  final PlateQuarter quarter;
  final _Corner corner;
  final double size;

  @override
  Widget build(BuildContext context) {
    final r = Radius.circular(size);
    final radius = switch (corner) {
      _Corner.topLeft => BorderRadius.only(topLeft: r),
      _Corner.topRight => BorderRadius.only(topRight: r),
      _Corner.bottomLeft => BorderRadius.only(bottomLeft: r),
      _Corner.bottomRight => BorderRadius.only(bottomRight: r),
    };
    // The words sit between the Cook button and the rim. The band between them is narrow, so every quarter has the
    // same small block (icon, name, one line that ends in "..." when long) and the home screen test checks that it
    // clears both.
    final left = corner == _Corner.topLeft || corner == _Corner.bottomLeft;
    final top = corner == _Corner.topLeft || corner == _Corner.topRight;
    final cx = size * (left ? 0.565 : 0.435);
    final cy = size * (top ? 0.565 : 0.435);
    final w = size * 0.52;
    final h = size * 0.6;
    final shape = RoundedRectangleBorder(borderRadius: radius);
    return Material(
      key: quarter.key,
      color: quarter.style.color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: shape,
        onTap: quarter.onTap,
        child: Stack(children: [
          Positioned(
            left: cx - w / 2,
            top: cy - h / 2,
            width: w,
            height: h,
            // A long line is cut with "..." instead of the whole block shrinking to fit it (which made some quarters' text
            // smaller than others'); only a very large text size shrinks it, and then all four alike.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: w,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(quarter.style.icon, color: Colors.white, size: 26),
                  const SizedBox(height: 2),
                  Text(quarter.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  Text(quarter.line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.2)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The round button in the middle of the plate. With one meal planned for today it goes straight into cooking mode;
/// with several it asks which; with none it opens the meal plans.
class PlateCookButton extends StatelessWidget {
  const PlateCookButton({super.key, required this.meals});

  final List<PlannedMeal> meals;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final green = areaStyles[AppArea.plans]!.color;
    final accent = theme.brightness == Brightness.dark ? Color.lerp(green, Colors.white, 0.35)! : green;
    final cookable = [for (final m in meals) if (m.recipeHere) m];
    final first = meals.isEmpty ? null : (cookable.isEmpty ? meals.first : cookable.first);
    final name = first == null
        ? l10n.homeNothingPlanned
        : (meals.length > 1 ? '${first.entry.recipeName} +${meals.length - 1}' : first.entry.recipeName);

    void tap() {
      if (meals.isEmpty) {
        context.go('/plans');
      } else if (meals.length == 1 && meals.single.recipeHere) {
        context.go('/recipes/${meals.single.entry.recipeId}/cook');
      } else {
        showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (_) => _TodaySheet(meals: meals));
      }
    }

    return Semantics(
      button: true,
      label: meals.isEmpty ? '${l10n.homeToday}: $name' : '${l10n.homeCook}: $name',
      excludeSemantics: true,
      child: Material(
        color: theme.colorScheme.surface,
        elevation: 4,
        shape: CircleBorder(side: BorderSide(color: theme.scaffoldBackgroundColor, width: 6)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('plate-cook'),
          customBorder: const CircleBorder(),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(meals.isEmpty ? Icons.event_available_rounded : Icons.play_arrow_rounded, color: accent, size: 30),
                Text(meals.isEmpty ? l10n.homeToday : l10n.homeCook,
                    style: TextStyle(color: accent, fontSize: 15, fontWeight: FontWeight.w700)),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Today's meals when there is more than one (or the only one's recipe is not on the phone).
class _TodaySheet extends StatelessWidget {
  const _TodaySheet({required this.meals});

  final List<PlannedMeal> meals;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.homeToday, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final m in meals)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.entry.recipeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text(l10n.enumsMealType('v${m.entry.mealType}'),
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ]),
                ),
                FilledButton.tonalIcon(
                  key: Key('today-cook-${m.entry.id}'),
                  onPressed: m.recipeHere
                      ? () {
                          Navigator.pop(context);
                          context.go('/recipes/${m.entry.recipeId}/cook');
                        }
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(l10n.homeCook),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

enum CornerSide { topRight, bottomLeft, bottomRight }

/// A less frequent area filling one corner of the screen (FL-17, "Plate", corners hugging the plate): everything from
/// the screen's edges up to a curve that runs around the plate with an even gap. The cut-away part is not drawn and
/// takes no taps, so the plate under it keeps them. Its name and one short line sit in the screen's corner.
///
/// Builds a [Positioned], so it must be a direct child of the home screen's [Stack].
class PlateCorner extends StatelessWidget {
  const PlateCorner({
    super.key,
    required this.side,
    required this.area,
    required this.cutCentre,
    required this.cutRadius,
    required this.style,
    required this.label,
    this.hint,
    required this.onTap,
    this.labelKey,
  });

  final CornerSide side;

  /// The corner's box and the circle cut out of it, in the parent [Stack]'s coordinates.
  final Rect area;
  final Offset cutCentre;
  final double cutRadius;
  final AreaStyle style;
  final String label;
  /// A second line under the name; none for an area that has nothing to say (Measurement units).
  final String? hint;
  final VoidCallback onTap;

  /// On the words, so tests and screen readers find the area by what it says.
  final Key? labelKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final right = side != CornerSide.bottomLeft;
    final words = Semantics(
      button: true,
      container: true,
      child: ConstrainedBox(
        key: labelKey,
        constraints: BoxConstraints(maxWidth: math.min(area.width - 32, 160)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Icon(style.icon, size: 22, color: dark ? Color.lerp(style.color, Colors.white, 0.45) : style.color),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 2,
                textAlign: right ? TextAlign.right : TextAlign.left,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w700, height: 1.25)),
            if (hint != null) ...[
              const SizedBox(height: 2),
              Text(hint!,
                  maxLines: 2,
                  textAlign: right ? TextAlign.right : TextAlign.left,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
    return Positioned.fromRect(
      rect: area,
      child: ClipPath(
        clipper: _CornerClipper(cutCentre - area.topLeft, cutRadius),
        child: Material(
          color: Color.lerp(scheme.surface, style.color, dark ? 0.28 : 0.14),
          child: InkWell(
            onTap: onTap,
            child: Stack(children: [
              Positioned(
                top: side == CornerSide.topRight ? 16 : null,
                bottom: side == CornerSide.topRight ? null : 16,
                left: right ? null : 16,
                right: right ? 16 : null,
                child: words,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CornerClipper extends CustomClipper<Path> {
  const _CornerClipper(this.centre, this.radius);

  final Offset centre;
  final double radius;

  @override
  Path getClip(Size size) => Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addOval(Rect.fromCircle(center: centre, radius: radius)),
      );

  @override
  bool shouldReclip(_CornerClipper old) => old.centre != centre || old.radius != radius;
}
