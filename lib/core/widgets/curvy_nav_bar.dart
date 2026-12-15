import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/count_pop.dart';

/// Marks a subtree whose [StatefulShellRoute] already hosts the shared bottom
/// navigation bar, so individual tab pages omit their own bar while still
/// working standalone in tests.
class BottomNavShellScope extends InheritedWidget {
  const BottomNavShellScope({super.key, required super.child});

  static bool hasShell(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BottomNavShellScope>() != null;

  @override
  bool updateShouldNotify(BottomNavShellScope oldWidget) => false;
}

/// One tab of a [CurvyNavBar].
class CurvyNavItem {
  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final int badge;

  const CurvyNavItem({
    required this.icon,
    this.selectedIcon,
    required this.label,
    this.badge = 0,
  });
}

/// The app's bottom bar, shared by buyer, seller and admin: a pale ribbon
/// with round ends that arches up in the middle (both edges bend the same
/// way), floating just above the home indicator. Icons sit along the arch,
/// and a large grey pill tilts with the curve as it glides to the chosen
/// tab, tucking into the round end on the first and last tabs.
///
/// Each tab is often its own page, so the bar is rebuilt on every switch.
/// [group] names the set of tabs; the bar remembers the last tab of each
/// group and glides from it, so the pill moves even across pages.
class CurvyNavBar extends StatelessWidget {
  final String group;
  final List<CurvyNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CurvyNavBar({
    super.key,
    required this.group,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  static final _lastIndex = <String, int>{};

  /// How thick the bar is in the middle.
  static const double _thickness = 62;

  /// How much higher the middle of the bar is than its ends.
  static const double _arch = 18;

  /// How much the bar's ends are thicker than its middle.
  static const double _flare = 6;

  /// Space between the bar and the sides of the screen.
  static const double _margin = 10;

  /// Space between the pill and the bar's edge.
  static const double _pillInset = 6;

  /// The bar's full height, home-indicator area included. Pages that let
  /// their content run behind the bar (`Scaffold.extendBody`) add this to
  /// the bottom padding of their lists, so the last item can scroll clear.
  static double clearance(BuildContext context) {
    // viewPadding, not padding: a Scaffold with extendBody overrides the
    // padding its body sees.
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    // The ends hang lower than the middle; the home indicator sits below
    // the middle.
    final below = inset > 0 ? math.max(inset - _arch - _flare, 4.0) : 10.0;
    return _thickness + 2 * _arch + _flare + below;
  }

  @override
  Widget build(BuildContext context) {
    final from = (_lastIndex[group] ?? currentIndex).toDouble();
    _lastIndex[group] = currentIndex;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final colors = AppColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: clearance(context),
      child: Stack(
        children: [
          // Single frosted-glass pass across both the ribbon and the strip
          // below it so scrolling only composites one BackdropFilter layer.
          Positioned.fill(
            child: ClipPath(
              clipper: const _GlassRegionClipper(margin: _margin),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          // Soft tint only under the ribbon (home-indicator strip), without a
          // second blur pass.
          Positioned.fill(
            child: ClipPath(
              clipper: const _BelowClipper(margin: _margin),
              child: ColoredBox(
                color: colors.background.withValues(alpha: 0.2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _margin),
            child: LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth;
              final g = _Arch(
                  width: w, arch: _arch, thickness: _thickness, flare: _flare);
              final slot = w / items.length;
              final pillWidth = math.min(slot * 1.12, 112.0);
              double pillCentre(double x) {
                final min = pillWidth / 2 + _pillInset + 2;
                return x.clamp(min, w - min);
              }

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _RibbonPainter(geometry: g, dark: dark),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(
                                begin: from, end: currentIndex.toDouble()),
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 450),
                            curve: Curves.easeOutCubic,
                            builder: (context, t, _) {
                              final cx = pillCentre(slot * (t + 0.5));
                              final h = g.thicknessAt(cx) - 2 * _pillInset;
                              return Positioned(
                                left: cx - pillWidth / 2,
                                top: g.middle(cx) - h / 2,
                                width: pillWidth,
                                height: h,
                                child: Transform.rotate(
                                  angle: g.slope(cx),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius:
                                          BorderRadius.circular(h / 2),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: dark
                                            ? [
                                                colors.accent,
                                                colors.accentDark,
                                              ]
                                            : [
                                                colors.primary,
                                                colors.primaryDark,
                                              ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: (dark
                                                  ? colors.accentDark
                                                  : colors.primaryDark)
                                              .withValues(alpha: 0.28),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          for (var i = 0; i < items.length; i++)
                            Positioned(
                              left: slot * i,
                              width: slot,
                              top: g.middle(slot * (i + 0.5)) - _thickness / 2,
                              height: _thickness,
                              child: _Tab(
                                item: items[i],
                                selected: i == currentIndex,
                                reduceMotion: reduceMotion,
                                // On the end tabs the pill is pushed inwards; move the
                                // chosen icon with it so it stays centred.
                                shift: pillCentre(slot * (i + 0.5)) -
                                    slot * (i + 0.5),
                                angle: g.slope(slot * (i + 0.5)),
                                onTap: () => onTap(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// The ribbon's shape. Both edges are parabolas, highest in the middle; the
/// bottom one bends a little more, so the ends are slightly thicker.
class _Arch {
  final double width;
  final double arch;
  final double thickness;
  final double flare;

  const _Arch({
    required this.width,
    required this.arch,
    required this.thickness,
    required this.flare,
  });

  double _u2(double x) {
    final u = 2 * x / width - 1;
    return u * u;
  }

  double top(double x) => arch * _u2(x);

  double bottom(double x) => thickness + (arch + flare) * _u2(x);

  double middle(double x) => (top(x) + bottom(x)) / 2;

  double thicknessAt(double x) => bottom(x) - top(x);

  /// The angle of the bar's centre line at [x].
  double slope(double x) {
    final u = 2 * x / width - 1;
    return math.atan((arch + flare / 2) * 4 * u / width);
  }
}

class _Tab extends StatelessWidget {
  final CurvyNavItem item;
  final bool selected;
  final bool reduceMotion;
  final double shift;
  final double angle;
  final VoidCallback onTap;

  const _Tab({
    required this.item,
    required this.selected,
    required this.reduceMotion,
    required this.shift,
    required this.angle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget icon = AnimatedSwitcher(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
      child: Icon(
        selected ? (item.selectedIcon ?? item.icon) : item.icon,
        key: ValueKey(selected),
        size: 25,
        color: selected
            ? (dark ? colors.onAccent : Colors.white)
            : colors.text.withValues(alpha: dark ? 0.72 : 0.68),
      ),
    );
    if (item.badge > 0) {
      icon = Badge(
        label: Text(formatCount(item.badge > 99 ? 99 : item.badge)),
        backgroundColor: colors.accentStrong,
        textColor: colors.onAccent,
        child: icon,
      );
    }
    icon = CountPop(count: item.badge, child: icon);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        child: InkResponse(
          onTap: onTap,
          radius: 30,
          child: Center(
            child: Transform.translate(
              offset: Offset(selected ? shift : 0, 0),
              child: Transform.rotate(angle: angle, child: icon),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ribbon's outline: both edges follow [_Arch], each end a semicircle.
Path _ribbonPath(_Arch g, Size size) {
  final w = size.width;
  // Each end is a semicircle as tall as the bar there: find the radius r
  // whose centre, r in from the edge, fits the bar's thickness.
  var r = g.thicknessAt(0) / 2;
  for (var i = 0; i < 4; i++) {
    r = g.thicknessAt(r) / 2;
  }

  final path = Path()..moveTo(r, g.top(r));
  const steps = 48;
  for (var i = 1; i <= steps; i++) {
    final x = r + (w - 2 * r) * i / steps;
    path.lineTo(x, g.top(x));
  }
  path.arcToPoint(Offset(w - r, g.bottom(w - r)),
      radius: Radius.circular(g.thicknessAt(w - r) / 2));
  for (var i = 1; i <= steps; i++) {
    final x = w - r - (w - 2 * r) * i / steps;
    path.lineTo(x, g.bottom(x));
  }
  path.arcToPoint(Offset(r, g.top(r)),
      radius: Radius.circular(g.thicknessAt(r) / 2));
  return path..close();
}

/// Union of the ribbon and the strip below its centre line, so one
/// `BackdropFilter` blurs both regions together.
class _GlassRegionClipper extends CustomClipper<Path> {
  final double margin;

  const _GlassRegionClipper({required this.margin});

  @override
  Path getClip(Size size) {
    final (below, bar) = _belowAndBarPaths(size, margin);
    return Path.combine(PathOperation.union, below, bar);
  }

  @override
  bool shouldReclip(_GlassRegionClipper old) => old.margin != margin;
}

/// Everything under the bar's centre line, across the full width, except
/// the bar itself: the bar's own glass covers that.
class _BelowClipper extends CustomClipper<Path> {
  final double margin;

  const _BelowClipper({required this.margin});

  @override
  Path getClip(Size size) {
    final (below, bar) = _belowAndBarPaths(size, margin);
    return Path.combine(PathOperation.difference, below, bar);
  }

  @override
  bool shouldReclip(_BelowClipper old) => old.margin != margin;
}

(Path, Path) _belowAndBarPaths(Size size, double margin) {
  final w = size.width - 2 * margin;
  final g = _Arch(
      width: w,
      arch: CurvyNavBar._arch,
      thickness: CurvyNavBar._thickness,
      flare: CurvyNavBar._flare);
  final below = Path()..moveTo(0, size.height);
  below.lineTo(0, g.middle(0));
  const steps = 48;
  for (var i = 0; i <= steps; i++) {
    final x = w * i / steps;
    below.lineTo(x + margin, g.middle(x));
  }
  below
    ..lineTo(size.width, g.middle(w))
    ..lineTo(size.width, size.height)
    ..close();
  final bar = _ribbonPath(g, Size(w, size.height)).shift(Offset(margin, 0));
  return (below, bar);
}

/// The ribbon: both edges follow [_Arch], each end is a semicircle. It is
/// lit from above: a soft white-to-grey fill, a bright line along the top
/// edge, and a wide, soft shadow instead of a hard outline.
class _RibbonPainter extends CustomPainter {
  final _Arch geometry;
  final bool dark;

  const _RibbonPainter({required this.geometry, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final path = _ribbonPath(geometry, size);
    final bounds = path.getBounds();

    // Wide, soft shadow, a little below the bar. Only outside it: the bar
    // is see-through, and a shadow under the glass would grey it.
    canvas.save();
    canvas.clipPath(Path.combine(
        PathOperation.difference, Path()..addRect(bounds.inflate(40)), path));
    canvas.drawPath(
      path.shift(const Offset(0, 6)),
      Paint()
        ..color = Colors.black.withValues(alpha: dark ? 0.55 : 0.13)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.restore();

    // Fill lit from above.
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xA62A1F19), Color(0x991E1612)]
              : const [Color(0xB3FFFBF6), Color(0xA6F5EAE0)],
        ).createShader(bounds),
    );

    // A faint edge so it holds its shape on light pages.
    canvas.drawPath(
      path,
      Paint()
        ..color = (dark ? Colors.white : Colors.black)
            .withValues(alpha: dark ? 0.08 : 0.05)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // Highlight along the top edge, like light catching a curved surface.
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(
      path.shift(const Offset(0, 1.5)),
      Paint()
        ..color = Colors.white.withValues(alpha: dark ? 0.10 : 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RibbonPainter old) =>
      old.dark != dark || old.geometry.width != geometry.width;
}
