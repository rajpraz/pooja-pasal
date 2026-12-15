import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';

/// The app's design tokens: the few sizes every screen picks from, so
/// corners, gaps and text look the same everywhere. Colours live in
/// [AppColors]; component styles (buttons, inputs, cards, sheets) in
/// `AppTheme`.
///
/// Use these instead of raw numbers. If a screen seems to need a value that
/// isn't here, it is usually a sign the screen should use one that is.

/// Corner radii, smallest to largest.
abstract final class AppRadius {
  /// Thin bars, small badges, tags.
  static const double xs = 6;

  /// Thumbnails, icon tiles, small buttons, chips inside cards.
  static const double sm = 10;

  /// List rows, inner panels, image wells.
  static const double md = 12;

  /// Cards, inputs, buttons, snackbars (the theme's default).
  static const double lg = 16;

  /// Dialogs, large hero panels.
  static const double xl = 20;

  /// Sheets' top corners, avatars' rounded squares.
  static const double xxl = 28;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// Spacing on a 4-point grid.
abstract final class AppSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Side padding of a page's content.
  static const double page = 16;
}

/// Type sizes. Weights: w400 body, w600 emphasis and titles, w700 numbers
/// and page headings, w800 only for the brand wordmark.
abstract final class AppText {
  /// Badges and counters.
  static const double micro = 10;

  /// Captions, meta lines, helper text.
  static const double caption = 11;
  static const double small = 12;

  /// Secondary body text.
  static const double bodySmall = 13;

  /// Body text (the default).
  static const double body = 14;

  /// Row titles, prominent body.
  static const double subtitle = 16;

  /// Section and dialog titles.
  static const double title = 18;

  /// Large numbers inside cards.
  static const double number = 20;

  /// Page headings.
  static const double headline = 22;

  /// Hero numbers.
  static const double display = 28;

  /// Brand wordmark only.
  static const double brand = 30;

  /// Headings are set in a serif, like the logo's lettering; everything
  /// else stays in the system font. Both faces ship with the phone
  /// (Charter on iOS, Noto Serif on Android), so nothing is bundled, and
  /// Nepali falls back to the system's Devanagari face.
  static const String headingFamily = 'Charter';
  static const List<String> headingFallback = ['serif'];

  static TextStyle heading(double size, {Color? color, double? height}) =>
      TextStyle(
          fontFamily: headingFamily,
          fontFamilyFallback: headingFallback,
          fontSize: size,
          height: height,
          fontWeight: FontWeight.w700,
          color: color);
}

/// The one card look: flat surface with a hairline border, no shadow.
/// (Sticky bottom bars may lift with [AppShadow.bar] / [AppShadow.barOf].)
abstract final class AppCard {
  static BoxDecoration decoration({
    BuildContext? context,
    double radius = AppRadius.lg,
    Color? color,
    Color? borderColor,
  }) {
    final palette = context != null ? AppColors.of(context) : AppColors.palette;
    return BoxDecoration(
      color: color ?? palette.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? palette.border),
    );
  }
}

abstract final class AppShadow {
  /// For bars pinned to the bottom of a scrolling page (checkout, cart).
  static List<BoxShadow> get bar => [
        BoxShadow(
            color: AppColors.shadow,
            blurRadius: 12,
            offset: const Offset(0, -2)),
      ];

  static List<BoxShadow> barOf(BuildContext context) => [
        BoxShadow(
            color: AppColors.of(context).shadow,
            blurRadius: 12,
            offset: const Offset(0, -2)),
      ];
}
