import 'package:flutter/material.dart';

/// One set of the app's colors. [light] is the original warm-cream Pooja
/// Pasal design; [dark] keeps the same saffron/maroon character on a deep
/// brown so the brand still reads at night.
class AppPalette extends ThemeExtension<AppPalette> {
  final Color primary; // deep maroon: headings, icons, nav
  final Color primaryDark;
  final Color accent; // vivid saffron-orange: CTAs
  final Color accentDark;
  final Color accentLight;

  /// Saffron for anything that must be read: button fills under [onAccent],
  /// and saffron text. [accent] itself is too light for that on cream.
  final Color accentStrong;
  final Color onAccent;
  final Color background; // page background
  final Color surface; // cards, sheets, app bars
  final Color card; // soft tinted fills (chips, image wells)
  final Color text;
  final Color muted;
  final Color border;
  final Color success;
  final Color error;
  final Color khaltiPurple;
  final Color fonepayBlue;
  final Color festivalSlate;
  final Color festivalRose;
  final Color shadow;

  const AppPalette({
    required this.primary,
    required this.primaryDark,
    required this.accent,
    required this.accentDark,
    required this.accentLight,
    required this.accentStrong,
    required this.onAccent,
    required this.background,
    required this.surface,
    required this.card,
    required this.text,
    required this.muted,
    required this.border,
    required this.success,
    required this.error,
    required this.khaltiPurple,
    required this.fonepayBlue,
    required this.festivalSlate,
    required this.festivalRose,
    required this.shadow,
  });

  @override
  AppPalette copyWith({
    Color? primary,
    Color? primaryDark,
    Color? accent,
    Color? accentDark,
    Color? accentLight,
    Color? accentStrong,
    Color? onAccent,
    Color? background,
    Color? surface,
    Color? card,
    Color? text,
    Color? muted,
    Color? border,
    Color? success,
    Color? error,
    Color? khaltiPurple,
    Color? fonepayBlue,
    Color? festivalSlate,
    Color? festivalRose,
    Color? shadow,
  }) =>
      AppPalette(
        primary: primary ?? this.primary,
        primaryDark: primaryDark ?? this.primaryDark,
        accent: accent ?? this.accent,
        accentDark: accentDark ?? this.accentDark,
        accentLight: accentLight ?? this.accentLight,
        accentStrong: accentStrong ?? this.accentStrong,
        onAccent: onAccent ?? this.onAccent,
        background: background ?? this.background,
        surface: surface ?? this.surface,
        card: card ?? this.card,
        text: text ?? this.text,
        muted: muted ?? this.muted,
        border: border ?? this.border,
        success: success ?? this.success,
        error: error ?? this.error,
        khaltiPurple: khaltiPurple ?? this.khaltiPurple,
        fonepayBlue: fonepayBlue ?? this.fonepayBlue,
        festivalSlate: festivalSlate ?? this.festivalSlate,
        festivalRose: festivalRose ?? this.festivalRose,
        shadow: shadow ?? this.shadow,
      );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentDark: Color.lerp(accentDark, other.accentDark, t)!,
      accentLight: Color.lerp(accentLight, other.accentLight, t)!,
      accentStrong: Color.lerp(accentStrong, other.accentStrong, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      success: Color.lerp(success, other.success, t)!,
      error: Color.lerp(error, other.error, t)!,
      khaltiPurple: Color.lerp(khaltiPurple, other.khaltiPurple, t)!,
      fonepayBlue: Color.lerp(fonepayBlue, other.fonepayBlue, t)!,
      festivalSlate: Color.lerp(festivalSlate, other.festivalSlate, t)!,
      festivalRose: Color.lerp(festivalRose, other.festivalRose, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }

  static const light = AppPalette(
    primary: Color(0xFF7A1E1E),
    primaryDark: Color(0xFF5C1414),
    accent: Color(0xFFE8590C),
    accentDark: Color(0xFFC24A0A),
    accentLight: Color(0xFFFF8A3D),
    accentStrong: Color(0xFFB84408),
    onAccent: Color(0xFFFFFFFF),
    background: Color(0xFFFDF6EE),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFF3E0),
    text: Color(0xFF2B1B12),
    muted: Color(0xFF7A5E4E),
    border: Color(0xFFF0DFC5),
    success: Color(0xFF2E9E44),
    error: Color(0xFFC0392B),
    khaltiPurple: Color(0xFF5C2D91),
    fonepayBlue: Color(0xFF1565C0),
    festivalSlate: Color(0xFF3B3B58),
    festivalRose: Color(0xFFB23A6B),
    shadow: Color(0x14000000),
  );

  static const dark = AppPalette(
    primary: Color(0xFFF08C7E),
    primaryDark: Color(0xFF8E2A24),
    accent: Color(0xFFFF8A3D),
    accentDark: Color(0xFFE8590C),
    accentLight: Color(0xFFFFB27A),
    accentStrong: Color(0xFFFF8A3D),
    onAccent: Color(0xFF16100C),
    background: Color(0xFF16100C),
    surface: Color(0xFF221914),
    card: Color(0xFF2E221A),
    text: Color(0xFFF6ECE2),
    muted: Color(0xFFBFA594),
    border: Color(0xFF3B2C22),
    success: Color(0xFF55C46F),
    error: Color(0xFFF0705F),
    khaltiPurple: Color(0xFFB794E6),
    fonepayBlue: Color(0xFF6FA8F0),
    festivalSlate: Color(0xFF4A4A6E),
    festivalRose: Color(0xFFC94F80),
    shadow: Color(0x66000000),
  );
}

/// The colors of the palette in use. `App` switches it with the theme
/// (system, light or dark) and rebuilds the tree, so widgets just read
/// `AppColors.x` and get the right shade.
class AppColors {
  /// Fixed brand colours for surfaces that carry white text (banners,
  /// badges, festival tiles): the same in light and dark so the contrast
  /// never drops.
  static const Color brand = Color(0xFF7A1E1E);
  static const Color brandDeep = Color(0xFF4A1010);
  static const Color saffron = Color(0xFFE8590C);

  static AppPalette _palette = AppPalette.light;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? _palette;

  static AppPalette get palette => _palette;

  static void use(AppPalette palette) => _palette = palette;

  static bool get isDark => identical(_palette, AppPalette.dark);

  static Color get primary => _palette.primary;
  static Color get primaryDark => _palette.primaryDark;
  static Color get accent => _palette.accent;
  static Color get accentDark => _palette.accentDark;
  static Color get accentLight => _palette.accentLight;
  static Color get accentStrong => _palette.accentStrong;
  static Color get onAccent => _palette.onAccent;
  static Color get background => _palette.background;
  static Color get surface => _palette.surface;
  static Color get card => _palette.card;
  static Color get text => _palette.text;
  static Color get muted => _palette.muted;
  static Color get border => _palette.border;
  static Color get success => _palette.success;
  static Color get error => _palette.error;
  static Color get khaltiPurple => _palette.khaltiPurple;
  static Color get fonepayBlue => _palette.fonepayBlue;
  static Color get festivalSlate => _palette.festivalSlate;
  static Color get festivalRose => _palette.festivalRose;
  static Color get shadow => _palette.shadow;
}
