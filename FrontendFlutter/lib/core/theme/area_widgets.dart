import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'area_style.dart';

/// The look every list screen shares (FL-17): a header in the area's own colour with rounded bottom corners, a
/// bigger bold title with a count, tinted odd rows, pill badges and a labelled add button.

const _headerRadius = Radius.circular(28);

/// White text on the header: the area colours are deep enough for it in light and dark.
const _onHeader = Colors.white;

/// The header of a list screen. [subtitle], [progress] and [search] sit under the title row.
class AreaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AreaAppBar({
    super.key,
    required this.area,
    required this.title,
    this.count,
    this.subtitle,
    this.progress,
    this.search,
    this.below,
    this.belowHeight = 0,
    this.leading,
    this.actions,
  });

  final AppArea area;
  final String title;

  /// A number shown in a pill next to the title (how many recipes, lists, ...).
  final int? count;
  final String? subtitle;

  /// 0..1, drawn as a bar under the subtitle.
  final double? progress;

  /// A field shown on a white pill inside the header (the recipe search).
  final Widget? search;

  /// Anything else under the title (the statistics tabs and period picker), [belowHeight] tall.
  final Widget? below;
  final double belowHeight;
  final Widget? leading;
  final List<Widget>? actions;

  double get _bottomHeight =>
      (subtitle == null ? 0 : 22) + (progress == null ? 0 : 20) + (search == null ? 0 : 56) + (below == null ? 0 : belowHeight) + 16;

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + _bottomHeight);

  @override
  Widget build(BuildContext context) {
    final color = areaStyles[area]!.color;
    return AppBar(
      backgroundColor: color,
      foregroundColor: _onHeader,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: _headerRadius)),
      leading: leading,
      actions: actions,
      titleSpacing: leading == null && Navigator.of(context).canPop() ? null : 16,
      title: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: _onHeader),
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 10),
          Container(
            key: const Key('area-count'),
            constraints: const BoxConstraints(minWidth: 26),
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _onHeader.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(13)),
            child: Text('$count', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _onHeader)),
          ),
        ],
      ]),
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(_bottomHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (subtitle != null)
              SizedBox(
                height: 22,
                child: Text(subtitle!, style: TextStyle(fontSize: 14, color: _onHeader.withValues(alpha: 0.95))),
              ),
            if (progress != null)
              SizedBox(
                height: 20,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      key: const Key('area-progress'),
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 8,
                      color: _onHeader,
                      backgroundColor: _onHeader.withValues(alpha: 0.28),
                    ),
                  ),
                ),
              ),
            if (search != null) SizedBox(height: 56, child: Align(alignment: Alignment.bottomCenter, child: search)),
            if (below != null) SizedBox(width: double.infinity, height: belowHeight, child: below),
          ]),
        ),
      ),
    );
  }
}

/// A rounded search field for the header: a pill on the surface colour.
InputDecoration areaSearchDecoration(BuildContext context, AppArea area, String hint) {
  final scheme = Theme.of(context).colorScheme;
  return InputDecoration(
    hintText: hint,
    prefixIcon: Icon(Icons.search, color: areaStyles[area]!.color),
    filled: true,
    fillColor: scheme.surface,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(vertical: 12),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
  );
}

/// Tint for every other row. Null on the even rows so they keep the plain surface.
Color? zebraColor(BuildContext context, AppArea area, int index) {
  if (index.isEven) return null;
  final theme = Theme.of(context);
  final strength = theme.brightness == Brightness.dark ? 0.16 : 0.07;
  return Color.alphaBlend(areaStyles[area]!.color.withValues(alpha: strength), theme.colorScheme.surface);
}

/// A small rounded badge in the area's colour (a rating, a quantity).
class AreaPill extends StatelessWidget {
  const AreaPill({super.key, required this.area, required this.text});

  final AppArea area;
  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = areaStyles[area]!.color;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: color.withValues(alpha: dark ? 0.28 : 0.15), borderRadius: BorderRadius.circular(14)),
      // A Row, not `alignment:`, so the pill is as wide as its text instead of filling the space it is given.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final label = Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: dark ? Color.lerp(color, Colors.white, 0.6) : Color.lerp(color, Colors.black, 0.25),
            ),
          );
          // With a bounded width the text may shrink to an ellipsis; with none (inside a Row) it is as long as it is.
          return Row(mainAxisSize: MainAxisSize.min, children: [constraints.hasBoundedWidth ? Flexible(child: label) : label]);
        },
      ),
    );
  }
}

/// A small caps label that starts a group of rows ("TO BUY", a household name).
class AreaSectionLabel extends StatelessWidget {
  const AreaSectionLabel(this.text, {super.key, required this.area, this.muted = false, this.trailing});

  final String text;
  final AppArea area;
  final bool muted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = areaStyles[area]!.color;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 6),
      child: Row(children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: muted ? scheme.onSurfaceVariant : (dark ? Color.lerp(color, Colors.white, 0.5) : color),
            ),
          ),
        ),
        ?trailing,
      ]),
    );
  }
}

/// The add button of a list screen: the area's colour with the action named on it.
class AreaFab extends StatelessWidget {
  const AreaFab({super.key, required this.area, required this.label, required this.onPressed, this.icon = Icons.add});

  final AppArea area;
  final String label;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
        backgroundColor: areaStyles[area]!.color,
        foregroundColor: Colors.white,
        icon: Icon(icon),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        tooltip: label,
        onPressed: onPressed,
      );
}

/// One entry of an [AreaSpeedDial].
class DialAction {
  const DialAction({required this.key, required this.icon, required this.label, required this.onTap});

  final Key key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// A round + button that opens a menu of labelled actions over a dimmed screen (first action nearest the button).
/// The menu is a dialog route, so Back and a tap outside close it.
class AreaSpeedDial extends StatelessWidget {
  const AreaSpeedDial({super.key, required this.area, required this.tooltip, required this.actions});

  final AppArea area;
  final String tooltip;
  final List<DialAction> actions;

  @override
  Widget build(BuildContext context) => FloatingActionButton(
        backgroundColor: areaStyles[area]!.color,
        foregroundColor: Colors.white,
        tooltip: tooltip,
        onPressed: () => showGeneralDialog<void>(
          context: context,
          barrierDismissible: true,
          barrierLabel: tooltip,
          barrierColor: Colors.black54,
          transitionDuration: const Duration(milliseconds: 150),
          pageBuilder: (dialogContext, _, _) => _DialMenu(area: area, actions: actions),
        ),
        child: const Icon(Icons.add),
      );
}

class _DialMenu extends StatelessWidget {
  const _DialMenu({required this.area, required this.actions});

  final AppArea area;
  final List<DialAction> actions;

  @override
  Widget build(BuildContext context) {
    final color = areaStyles[area]!.color;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final a in actions.reversed) ...[
              Material(
                color: dark ? Color.lerp(color, Colors.black, 0.2) : Color.lerp(color, Colors.white, 0.82),
                elevation: 6,
                borderRadius: BorderRadius.circular(26),
                child: InkWell(
                  key: a.key,
                  borderRadius: BorderRadius.circular(26),
                  onTap: () {
                    Navigator.of(context).pop();
                    a.onTap();
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 22, 14),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(a.icon, color: dark ? Colors.white : Color.lerp(color, Colors.black, 0.4)),
                      const SizedBox(width: 10),
                      Text(
                        a.label,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: dark ? Colors.white : Color.lerp(color, Colors.black, 0.4),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            FloatingActionButton(
              key: const Key('dial-close'),
              backgroundColor: color,
              foregroundColor: Colors.white,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context).pop(),
              child: const Icon(Icons.close),
            ),
          ]),
        ),
      ),
    );
  }
}
