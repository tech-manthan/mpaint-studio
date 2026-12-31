import 'package:material_ui/material_ui.dart';

/// The "Paper and ink" colours from the MPaint Studio design.
@immutable
class StudioColors extends ThemeExtension<StudioColors> {
  const StudioColors({
    required this.desk,
    required this.bar,
    required this.sheet,
    required this.raise,
    required this.text,
    required this.text2,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.scrim,
    required this.shadow,
  });

  /// Around the canvas.
  final Color desk;

  /// Floating pills over the canvas.
  final Color bar;

  /// Panels.
  final Color sheet;

  /// Inputs and groups inside panels.
  final Color raise;
  final Color text, text2, line, accent, onAccent;

  /// Selected rows.
  final Color accentSoft;
  final Color scrim;
  final Color shadow;

  /// The paper colour a new drawing starts with.
  static const paper = Color(0xFFFBF8F1);

  static const light = StudioColors(
    desk: Color(0xFFE6E3DC),
    bar: Color(0xF2FFFFFF),
    sheet: Color(0xFFFFFFFF),
    raise: Color(0xFFF2F0EB),
    text: Color(0xFF17171A),
    text2: Color(0xFF55555C),
    line: Color(0xFFDAD7D0),
    accent: Color(0xFFC43D24),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFF8E4DE),
    scrim: Color(0x4D17171A),
    shadow: Color(0x29281E14),
  );

  static const dark = StudioColors(
    desk: Color(0xFF131316),
    bar: Color(0xF0242429),
    sheet: Color(0xFF1F1F24),
    raise: Color(0xFF2C2C33),
    text: Color(0xFFF2F1EE),
    text2: Color(0xFFABAAB2),
    line: Color(0xFF3A3A42),
    accent: Color(0xFFFF6B4E),
    onAccent: Color(0xFF1C0B06),
    accentSoft: Color(0xFF3D2620),
    scrim: Color(0x80000000),
    shadow: Color(0x8C000000),
  );

  static StudioColors of(BuildContext context) => Theme.of(context).extension<StudioColors>() ?? light;

  List<BoxShadow> get shadows => [BoxShadow(color: shadow, blurRadius: 28, offset: const Offset(0, 8))];

  @override
  StudioColors copyWith() => this;

  @override
  StudioColors lerp(StudioColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return StudioColors(
      desk: l(desk, other.desk),
      bar: l(bar, other.bar),
      sheet: l(sheet, other.sheet),
      raise: l(raise, other.raise),
      text: l(text, other.text),
      text2: l(text2, other.text2),
      line: l(line, other.line),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      accentSoft: l(accentSoft, other.accentSoft),
      scrim: l(scrim, other.scrim),
      shadow: l(shadow, other.shadow),
    );
  }
}

ThemeData studioTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? StudioColors.dark : StudioColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: c.accent,
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    surface: c.sheet,
    onSurface: c.text,
    onSurfaceVariant: c.text2,
    outline: c.line,
    outlineVariant: c.line,
    surfaceContainerHighest: c.raise,
  );
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.desk,
    extensions: [c],
    sliderTheme: SliderThemeData(
      activeTrackColor: c.accent,
      thumbColor: c.accent,
      inactiveTrackColor: c.line,
      overlayColor: c.accent.withValues(alpha: 0.12),
      trackHeight: 4,
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: c.text),
  );
  return base.copyWith(
    // Hindi letters come from Noto Sans Devanagari, shipped with the app, so
    // they look the same on every device.
    textTheme: base.textTheme.apply(
      fontFamily: 'Inter',
      fontFamilyFallback: scriptFallback,
      bodyColor: c.text,
      displayColor: c.text,
    ),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Inter', fontFamilyFallback: scriptFallback),
  );
}

/// Fonts for letters that a Latin font has none of: Indian scripts,
/// Arabic, Hebrew and more, all Noto (SIL Open Font License). Chinese,
/// Japanese and Korean come from the system's own fonts.
const scriptFallback = [
  'Noto Sans Devanagari',
  'Noto Sans Bengali',
  'Noto Sans Gurmukhi',
  'Noto Sans Gujarati',
  'Noto Sans Oriya',
  'Noto Sans Tamil',
  'Noto Sans Telugu',
  'Noto Sans Kannada',
  'Noto Sans Malayalam',
  'Noto Sans Sinhala',
  'Noto Sans Arabic',
  'Noto Sans Hebrew',
  'Noto Sans Thai',
  'Noto Sans Lao',
  'Noto Sans Khmer',
  'Noto Sans Myanmar',
  'Noto Sans Georgian',
  'Noto Sans Armenian',
  'Noto Sans Ethiopic',
];

/// Whether [text] reads right to left: its first letter is Arabic, Hebrew
/// or another right-to-left script.
bool readsRightToLeft(String text) {
  final m = RegExp(
    r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]|[A-Za-z\u00C0-\u058F\u0900-\u1FFF\u3040-\uFAFF]',
  ).firstMatch(text);
  if (m == null) return false;
  final u = m.group(0)!.codeUnitAt(0);
  return u >= 0x0590 && u <= 0x08FF || u >= 0xFB1D && u <= 0xFDFF || u >= 0xFE70;
}

/// Titles use Space Grotesk.
const titleFont = 'Space Grotesk';
