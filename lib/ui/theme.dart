/// Imara's colours and type. One palette, two platforms: Material 3 shapes and Roboto Flex on Android,
/// iOS proportions and the system font on iPhone. Read with `context.c` and `context.t`.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.bg,
    required this.card,
    required this.raised,
    required this.line,
    required this.outline,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.hero,
    required this.onHero,
    required this.heroSoft,
    required this.mint,
    required this.onMint,
    required this.brass,
    required this.onBrass,
    required this.danger,
    required this.dangerSoft,
    required this.onDangerSoft,
  });

  /// Page, cards and rows, hairlines and outlines, text.
  final Color bg, card, raised, line, outline, text, muted;
  final Color primary, onPrimary;

  /// The summary card on Home.
  final Color hero, onHero, heroSoft;

  /// Selected states, tracks, tonal buttons, icon circles.
  final Color mint, onMint;

  /// Attention: the meeting card, money to count, the keys.
  final Color brass, onBrass;
  final Color danger, dangerSoft, onDangerSoft;

  static const light = Palette(
    bg: Color(0xFFF7F6F1),
    card: Color(0xFFEDECE5),
    raised: Color(0xFFFFFFFF),
    line: Color(0xFFDCDAD1),
    outline: Color(0xFF75776F),
    text: Color(0xFF191C19),
    muted: Color(0xFF4A4E48),
    primary: Color(0xFF1C6B52),
    onPrimary: Color(0xFFFFFFFF),
    hero: Color(0xFF1C6B52),
    onHero: Color(0xFFFFFFFF),
    heroSoft: Color(0xFFBFE6D4),
    mint: Color(0xFFD4ECDF),
    onMint: Color(0xFF0E3224),
    brass: Color(0xFFF2C86E),
    onBrass: Color(0xFF392900),
    danger: Color(0xFFBA1A1A),
    dangerSoft: Color(0xFFFFDAD6),
    onDangerSoft: Color(0xFF410002),
  );

  static const dark = Palette(
    bg: Color(0xFF0F1412),
    card: Color(0xFF1A211E),
    raised: Color(0xFF222A26),
    line: Color(0xFF2C3531),
    outline: Color(0xFF88928D),
    text: Color(0xFFE3E6E1),
    muted: Color(0xFFBEC5BF),
    primary: Color(0xFF8ED5B5),
    onPrimary: Color(0xFF00382A),
    hero: Color(0xFF17493A),
    onHero: Color(0xFFE3E6E1),
    heroSoft: Color(0xFFA9DEC5),
    mint: Color(0xFF243F35),
    onMint: Color(0xFFCDEBDC),
    brass: Color(0xFFE8BE62),
    onBrass: Color(0xFF2E2100),
    danger: Color(0xFFFFB4AB),
    dangerSoft: Color(0xFF5C1512),
    onDangerSoft: Color(0xFFFFDAD6),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      bg: l(bg, other.bg),
      card: l(card, other.card),
      raised: l(raised, other.raised),
      line: l(line, other.line),
      outline: l(outline, other.outline),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      hero: l(hero, other.hero),
      onHero: l(onHero, other.onHero),
      heroSoft: l(heroSoft, other.heroSoft),
      mint: l(mint, other.mint),
      onMint: l(onMint, other.onMint),
      brass: l(brass, other.brass),
      onBrass: l(onBrass, other.onBrass),
      danger: l(danger, other.danger),
      dangerSoft: l(dangerSoft, other.dangerSoft),
      onDangerSoft: l(onDangerSoft, other.onDangerSoft),
    );
  }
}

/// Type roles. Android follows the M3 scale (Inala's house rules); iOS follows the HIG text styles.
@immutable
class Type extends ThemeExtension<Type> {
  const Type({
    required this.largeTitle,
    required this.title,
    required this.headline,
    required this.body,
    required this.support,
    required this.label,
    required this.section,
    required this.big,
    required this.tile,
    required this.amount,
  });

  /// Tab roots (iOS large title; on Android the same as [title]).
  final TextStyle largeTitle;

  /// Top bars and sheet titles.
  final TextStyle title;

  /// Card titles, the next meeting.
  final TextStyle headline;
  final TextStyle body, support, label, section;

  /// Summary numbers, tile numbers, amounts in rows.
  final TextStyle big, tile, amount;

  static const _tab = [FontFeature.tabularFigures()];
  static const flex = 'RobotoFlex';

  static Type android(Color text, Color muted, Color primary) {
    TextStyle s(double size, double height, int weight, {Color? color, double width = 100, List<FontFeature> features = const []}) => TextStyle(
      fontFamily: flex,
      fontSize: size,
      height: height / size,
      letterSpacing: 0,
      color: color ?? text,
      fontWeight: FontWeight.values[(weight ~/ 100) - 1],
      fontVariations: [FontVariation('wght', weight.toDouble()), if (width != 100) FontVariation('wdth', width)],
      fontFeatures: features,
    );
    return Type(
      largeTitle: s(24, 32, 600),
      title: s(22, 28, 600),
      headline: s(16, 24, 600),
      body: s(16, 24, 400),
      support: s(14, 20, 400, color: muted),
      label: s(12, 16, 500, color: muted),
      section: s(14, 20, 600, color: primary),
      big: s(32, 40, 700, width: 112.5, features: _tab),
      tile: s(22, 28, 700, width: 112.5, features: _tab),
      amount: s(16, 24, 600, features: _tab),
    );
  }

  /// [family] is null on a real iPhone (San Francisco); the screenshot tests pass a stand-in.
  static Type ios(Color text, Color muted, Color primary, {String? family}) {
    TextStyle s(double size, double height, FontWeight weight, {Color? color, double spacing = 0, List<FontFeature> features = const []}) =>
        TextStyle(fontFamily: family, fontSize: size, height: height / size, letterSpacing: spacing, color: color ?? text, fontWeight: weight, fontFeatures: features);
    return Type(
      largeTitle: s(34, 41, FontWeight.w700, spacing: 0.37),
      title: s(17, 22, FontWeight.w600, spacing: -0.41),
      headline: s(17, 22, FontWeight.w600, spacing: -0.41),
      body: s(17, 22, FontWeight.w400, spacing: -0.41),
      support: s(15, 20, FontWeight.w400, color: muted, spacing: -0.24),
      label: s(13, 18, FontWeight.w400, color: muted, spacing: -0.08),
      section: s(13, 18, FontWeight.w400, color: muted, spacing: -0.08),
      big: s(34, 41, FontWeight.w700, spacing: 0.37, features: _tab),
      tile: s(22, 28, FontWeight.w700, spacing: 0.35, features: _tab),
      amount: s(17, 22, FontWeight.w600, spacing: -0.41, features: _tab),
    );
  }

  @override
  Type copyWith() => this;

  @override
  Type lerp(ThemeExtension<Type>? other, double t) => t < .5 ? this : (other as Type? ?? this);
}

extension ThemeX on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
  Type get t => Theme.of(this).extension<Type>()!;
  bool get ios => Theme.of(this).platform == TargetPlatform.iOS || Theme.of(this).platform == TargetPlatform.macOS;
}

/// The iPhone look's font where San Francisco isn't available: the screenshot tests and the web build.
String? iosFontForTests;

/// Imara's palette, or the group's when it has chosen a colour: the accents follow it, the neutrals stay.
Palette paletteFor(Brightness b, int? colour) {
  final base = b == Brightness.light ? Palette.light : Palette.dark;
  if (colour == null) return base;
  final s = ColorScheme.fromSeed(seedColor: Color(colour), brightness: b, dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot);
  final light = b == Brightness.light;
  return Palette(
    bg: base.bg,
    card: base.card,
    raised: base.raised,
    line: base.line,
    outline: base.outline,
    text: base.text,
    muted: base.muted,
    primary: s.primary,
    onPrimary: s.onPrimary,
    hero: light ? s.primary : s.primaryContainer,
    onHero: light ? s.onPrimary : s.onPrimaryContainer,
    heroSoft: light ? s.inversePrimary : s.primary,
    mint: light ? s.primaryContainer.withValues(alpha: .7) : s.primaryContainer,
    onMint: s.onPrimaryContainer,
    brass: base.brass,
    onBrass: base.onBrass,
    danger: base.danger,
    dangerSoft: base.dangerSoft,
    onDangerSoft: base.onDangerSoft,
  );
}

ThemeData buildTheme(Brightness b, TargetPlatform platform, {int? colour}) {
  final p = paletteFor(b, colour);
  final ios = platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  final type = ios ? Type.ios(p.text, p.muted, p.primary, family: iosFontForTests) : Type.android(p.text, p.muted, p.primary);
  final scheme = ColorScheme(
    brightness: b,
    primary: p.primary,
    onPrimary: p.onPrimary,
    primaryContainer: p.mint,
    onPrimaryContainer: p.onMint,
    secondary: p.primary,
    onSecondary: p.onPrimary,
    secondaryContainer: p.mint,
    onSecondaryContainer: p.onMint,
    tertiary: p.brass,
    onTertiary: p.onBrass,
    error: p.danger,
    onError: b == Brightness.light ? Colors.white : const Color(0xFF690005),
    errorContainer: p.dangerSoft,
    onErrorContainer: p.onDangerSoft,
    surface: p.bg,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.raised,
    surfaceContainerLow: p.card,
    surfaceContainer: p.card,
    surfaceContainerHigh: p.card,
    surfaceContainerHighest: p.line,
    outline: p.outline,
    outlineVariant: p.line,
  );
  final base = ThemeData(useMaterial3: true, brightness: b, colorScheme: scheme, platform: platform, fontFamily: ios ? iosFontForTests : Type.flex);
  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    dividerColor: p.line,
    splashFactory: ios ? NoSplash.splashFactory : InkSparkle.splashFactory,
    extensions: [p, type],
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.iOS: CupertinoPageTransitionsBuilder(), TargetPlatform.android: PredictiveBackPageTransitionsBuilder()}),
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: b,
      primaryColor: p.primary,
      scaffoldBackgroundColor: p.bg,
      barBackgroundColor: p.bg.withValues(alpha: .86),
      textTheme: CupertinoTextThemeData(
        primaryColor: p.primary,
        // Not inherited, so the nav bar's title and back button can animate into each other.
        textStyle: type.body.copyWith(inherit: false),
        navTitleTextStyle: type.title.copyWith(inherit: false),
        navLargeTitleTextStyle: type.largeTitle.copyWith(inherit: false),
        navActionTextStyle: type.body.copyWith(inherit: false, color: p.primary),
        actionTextStyle: type.body.copyWith(inherit: false, color: p.primary),
        tabLabelTextStyle: type.label.copyWith(inherit: false, fontSize: 10, letterSpacing: .1),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: type.support.copyWith(color: p.bg),
    ),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), filled: false),
  );
}
