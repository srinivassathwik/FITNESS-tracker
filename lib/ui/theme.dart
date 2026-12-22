import 'package:material_ui/material_ui.dart';

/// Bundled font (Plus Jakarta Sans, SIL Open Font License). Works offline.
const kFont = 'PlusJakartaSans';

/// Colours for both themes. Text on every background keeps at least 4.5:1
/// contrast (checked in test/theme_test.dart).
class Pal {
  const Pal({
    required this.bg,
    required this.surface,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.warn,
    required this.bad,
    required this.onBad,
    required this.good,
    required this.line,
    required this.heroA,
    required this.heroB,
    required this.sky,
    required this.amber,
    required this.violet,
    required this.rose,
  });

  final Color bg, surface, text, muted, accent, onAccent, accentSoft, warn, bad, onBad, good, line;

  /// Hero card gradient (white text sits on it) and the colours that tell
  /// the metrics apart: distance = sky, energy = amber, time = violet.
  final Color heroA, heroB, sky, amber, violet, rose;

  /// Text colour on the hero card.
  static const onHero = Color(0xFFFFFFFF);

  static const light = Pal(
    bg: Color(0xFFF2F5F4),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF14201D),
    muted: Color(0xFF52625D),
    accent: Color(0xFF0F766E),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDDF3EF),
    warn: Color(0xFF9A4A06),
    bad: Color(0xFFB42318),
    onBad: Color(0xFFFFFFFF),
    good: Color(0xFF166534),
    line: Color(0xFFE3E9E6),
    heroA: Color(0xFF0F8B80),
    heroB: Color(0xFF0A4F4A),
    sky: Color(0xFF0284C7),
    amber: Color(0xFFD97706),
    violet: Color(0xFF6D5BD0),
    rose: Color(0xFFE11D48),
  );

  static const dark = Pal(
    bg: Color(0xFF0B1210),
    surface: Color(0xFF15201D),
    text: Color(0xFFE8F0ED),
    muted: Color(0xFFA3B7B0),
    accent: Color(0xFF2DD4BF),
    onAccent: Color(0xFF042F2B),
    accentSoft: Color(0xFF12332E),
    warn: Color(0xFFF5B14C),
    bad: Color(0xFFFCA5A5),
    onBad: Color(0xFF450A0A),
    good: Color(0xFF86EFAC),
    line: Color(0xFF22302C),
    heroA: Color(0xFF14746B),
    heroB: Color(0xFF0A3B37),
    sky: Color(0xFF38BDF8),
    amber: Color(0xFFFBBF24),
    violet: Color(0xFFA5B4FC),
    rose: Color(0xFFFB7185),
  );

  static Pal of(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark ? dark : light;

  ThemeData theme(Brightness b) {
    final base = ThemeData(brightness: b, useMaterial3: true, fontFamily: kFont);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: b).copyWith(
        primary: accent,
        onPrimary: onAccent,
        surface: surface,
        onSurface: text,
        error: bad,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: kFont, color: text, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
      ),
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: accentSoft,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: kFont,
            fontSize: 12,
            letterSpacing: 0.1,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? text : muted)),
        iconTheme: WidgetStateProperty.resolveWith((s) =>
            IconThemeData(color: s.contains(WidgetState.selected) ? accent : muted)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent, width: 2)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: bad)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: bad, width: 2)),
        labelStyle: TextStyle(color: muted),
        helperStyle: TextStyle(color: muted),
        errorStyle: TextStyle(color: bad),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(fontFamily: kFont, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(64, 52),
          side: BorderSide(color: line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontFamily: kFont, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.1),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accent, minimumSize: const Size(48, 48)),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? onAccent : muted),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? accent : line),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide(color: line)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          textStyle: const WidgetStatePropertyAll(
              TextStyle(fontFamily: kFont, fontWeight: FontWeight.w700, fontSize: 14)),
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? accentSoft : surface),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? text : muted),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: accentSoft,
        side: BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelStyle: TextStyle(fontFamily: kFont, color: text, fontWeight: FontWeight.w600),
      ),
      dividerColor: line,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: text,
        contentTextStyle: TextStyle(color: bg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
