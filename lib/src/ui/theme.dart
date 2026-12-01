import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Primary brand & base palette constants (light-mode defaults kept for static references).
const canvas = Color(0xFFF3F5F3);
const surface = Colors.white;
const ink = Color(0xFF111814);
const muted = Color(0xFF66706A);
const line = Color(0xFFE3E8E4);
const green = Color(0xFF2E7D4F);
const greenDeep = Color(0xFF1F5E3A);
const mint = Color(0xFFE2F1E6);
const butter = Color(0xFFF2EFD6);
const butterInk = Color(0xFF6B5B13);
const coral = Color(0xFFFBE8E4);
const coralInk = Color(0xFFB4382A);

// Wordmark colours sampled from the BaiBills logo artwork.
const brandGreen = Color(0xFF1A9637);
const brandBlue = Color(0xFF0F4CBA);

const logoAsset = 'assets/brand/logo.png';
const fontFamily = 'PlusJakartaSans';

/// Semantic colors for light and dark mode across BaiBills.
@immutable
class BaiPalette extends ThemeExtension<BaiPalette> {
  const BaiPalette({
    required this.backdrop,
    required this.canvas,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.green,
    required this.greenDeep,
    required this.mint,
    required this.heroBg,
    required this.bubbleBg,
    required this.wordmarkGreen,
    required this.wordmarkBlue,
    required this.paidBg,
    required this.paidFg,
    required this.paidBorder,
    required this.soonBg,
    required this.soonFg,
    required this.soonBorder,
    required this.overdueBg,
    required this.overdueFg,
    required this.overdueBorder,
    required this.laterBg,
    required this.laterFg,
    required this.laterBorder,
    required this.neutralBg,
    required this.neutralFg,
    required this.neutralBorder,
    required this.shadowColor,
  });

  final Color backdrop;
  final Color canvas;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color line;
  final Color green;
  final Color greenDeep;
  final Color mint;
  final Color heroBg;
  final Color bubbleBg;
  final Color wordmarkGreen;
  final Color wordmarkBlue;

  // Semantic badge tokens:
  // - paid: green (accepted / settled)
  // - soon: amber (warning / due soon)
  // - overdue: red (urgent / past due)
  // - later: blue (scheduled / upcoming)
  // - neutral: muted surface (secondary metadata)
  final Color paidBg;
  final Color paidFg;
  final Color paidBorder;
  final Color soonBg;
  final Color soonFg;
  final Color soonBorder;
  final Color overdueBg;
  final Color overdueFg;
  final Color overdueBorder;
  final Color laterBg;
  final Color laterFg;
  final Color laterBorder;
  final Color neutralBg;
  final Color neutralFg;
  final Color neutralBorder;
  final Color shadowColor;

  static const light = BaiPalette(
    backdrop: Color(0xFFE6EAE7),
    canvas: Color(0xFFF3F5F3),
    surface: Colors.white,
    ink: Color(0xFF111814),
    muted: Color(0xFF5F6B64),
    line: Color(0xFFDDE4DF),
    green: Color(0xFF2E7D4F),
    greenDeep: Color(0xFF1F5E3A),
    mint: Color(0xFFE2F1E6),
    heroBg: Color(0xFF2E7D4F),
    bubbleBg: Colors.white,
    wordmarkGreen: Color(0xFF1A9637),
    wordmarkBlue: Color(0xFF0F4CBA),
    paidBg: Color(0xFFDCFCE7),
    paidFg: Color(0xFF166534),
    paidBorder: Color(0xFF86EFAC),
    soonBg: Color(0xFFFEF3C7),
    soonFg: Color(0xFF92400E),
    soonBorder: Color(0xFFFCD34D),
    overdueBg: Color(0xFFFEE2E2),
    overdueFg: Color(0xFFB91C1C),
    overdueBorder: Color(0xFFFCA5A5),
    laterBg: Color(0xFFE0F2FE),
    laterFg: Color(0xFF075985),
    laterBorder: Color(0xFF7DD3FC),
    neutralBg: Color(0xFFEDF2EE),
    neutralFg: Color(0xFF47554E),
    neutralBorder: Color(0xFFD0DBD4),
    shadowColor: Color(0x0D0F2A1A),
  );

  static const dark = BaiPalette(
    backdrop: Color(0xFF0A0E0C),
    canvas: Color(0xFF101613),
    surface: Color(0xFF18221D),
    ink: Color(0xFFEDF3EF),
    muted: Color(0xFF9BA9A0),
    line: Color(0xFF2B3A32),
    green: Color(0xFF3EA66B),
    greenDeep: Color(0xFF7AE0A5),
    mint: Color(0xFF1B3A29),
    heroBg: Color(0xFF1E5236),
    bubbleBg: Color(0xFF18221D),
    wordmarkGreen: Color(0xFF4ADE80),
    wordmarkBlue: Color(0xFF60A5FA),
    paidBg: Color(0xFF123824),
    paidFg: Color(0xFF6EE7B7),
    paidBorder: Color(0xFF1F6E4A),
    soonBg: Color(0xFF3B290B),
    soonFg: Color(0xFFFCD34D),
    soonBorder: Color(0xFF855A14),
    overdueBg: Color(0xFF3E1518),
    overdueFg: Color(0xFFFCA5A5),
    overdueBorder: Color(0xFF8A262C),
    laterBg: Color(0xFF102C44),
    laterFg: Color(0xFF7DD3FC),
    laterBorder: Color(0xFF1E5580),
    neutralBg: Color(0xFF202C25),
    neutralFg: Color(0xFFC2CEC7),
    neutralBorder: Color(0xFF34453C),
    shadowColor: Color(0x33000000),
  );

  List<BoxShadow> get cardShadow => [
    BoxShadow(color: shadowColor, blurRadius: 18, offset: const Offset(0, 6)),
  ];

  static BaiPalette of(BuildContext context) =>
      Theme.of(context).extension<BaiPalette>() ?? light;

  @override
  BaiPalette copyWith({
    Color? backdrop,
    Color? canvas,
    Color? surface,
    Color? ink,
    Color? muted,
    Color? line,
    Color? green,
    Color? greenDeep,
    Color? mint,
    Color? heroBg,
    Color? bubbleBg,
    Color? wordmarkGreen,
    Color? wordmarkBlue,
    Color? paidBg,
    Color? paidFg,
    Color? paidBorder,
    Color? soonBg,
    Color? soonFg,
    Color? soonBorder,
    Color? overdueBg,
    Color? overdueFg,
    Color? overdueBorder,
    Color? laterBg,
    Color? laterFg,
    Color? laterBorder,
    Color? neutralBg,
    Color? neutralFg,
    Color? neutralBorder,
    Color? shadowColor,
  }) => BaiPalette(
    backdrop: backdrop ?? this.backdrop,
    canvas: canvas ?? this.canvas,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    line: line ?? this.line,
    green: green ?? this.green,
    greenDeep: greenDeep ?? this.greenDeep,
    mint: mint ?? this.mint,
    heroBg: heroBg ?? this.heroBg,
    bubbleBg: bubbleBg ?? this.bubbleBg,
    wordmarkGreen: wordmarkGreen ?? this.wordmarkGreen,
    wordmarkBlue: wordmarkBlue ?? this.wordmarkBlue,
    paidBg: paidBg ?? this.paidBg,
    paidFg: paidFg ?? this.paidFg,
    paidBorder: paidBorder ?? this.paidBorder,
    soonBg: soonBg ?? this.soonBg,
    soonFg: soonFg ?? this.soonFg,
    soonBorder: soonBorder ?? this.soonBorder,
    overdueBg: overdueBg ?? this.overdueBg,
    overdueFg: overdueFg ?? this.overdueFg,
    overdueBorder: overdueBorder ?? this.overdueBorder,
    laterBg: laterBg ?? this.laterBg,
    laterFg: laterFg ?? this.laterFg,
    laterBorder: laterBorder ?? this.laterBorder,
    neutralBg: neutralBg ?? this.neutralBg,
    neutralFg: neutralFg ?? this.neutralFg,
    neutralBorder: neutralBorder ?? this.neutralBorder,
    shadowColor: shadowColor ?? this.shadowColor,
  );

  @override
  BaiPalette lerp(ThemeExtension<BaiPalette>? other, double t) {
    if (other is! BaiPalette) return this;
    return BaiPalette(
      backdrop: Color.lerp(backdrop, other.backdrop, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      green: Color.lerp(green, other.green, t)!,
      greenDeep: Color.lerp(greenDeep, other.greenDeep, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      heroBg: Color.lerp(heroBg, other.heroBg, t)!,
      bubbleBg: Color.lerp(bubbleBg, other.bubbleBg, t)!,
      wordmarkGreen: Color.lerp(wordmarkGreen, other.wordmarkGreen, t)!,
      wordmarkBlue: Color.lerp(wordmarkBlue, other.wordmarkBlue, t)!,
      paidBg: Color.lerp(paidBg, other.paidBg, t)!,
      paidFg: Color.lerp(paidFg, other.paidFg, t)!,
      paidBorder: Color.lerp(paidBorder, other.paidBorder, t)!,
      soonBg: Color.lerp(soonBg, other.soonBg, t)!,
      soonFg: Color.lerp(soonFg, other.soonFg, t)!,
      soonBorder: Color.lerp(soonBorder, other.soonBorder, t)!,
      overdueBg: Color.lerp(overdueBg, other.overdueBg, t)!,
      overdueFg: Color.lerp(overdueFg, other.overdueFg, t)!,
      overdueBorder: Color.lerp(overdueBorder, other.overdueBorder, t)!,
      laterBg: Color.lerp(laterBg, other.laterBg, t)!,
      laterFg: Color.lerp(laterFg, other.laterFg, t)!,
      laterBorder: Color.lerp(laterBorder, other.laterBorder, t)!,
      neutralBg: Color.lerp(neutralBg, other.neutralBg, t)!,
      neutralFg: Color.lerp(neutralFg, other.neutralFg, t)!,
      neutralBorder: Color.lerp(neutralBorder, other.neutralBorder, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
    );
  }
}

/// Persists the user's light/dark/system theme preference.
class ThemeController extends ChangeNotifier {
  ThemeController([ThemeMode initial = ThemeMode.system]) : _mode = initial;

  static const _prefKey = 'baibills.theme_mode';
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  static Future<ThemeController> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      final mode = switch (saved) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      return ThemeController(mode);
    } catch (_) {
      return ThemeController();
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, mode.name);
    } catch (_) {}
  }

  void toggle(Brightness currentBrightness) {
    setMode(
      currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}

final softShadow = BaiPalette.light.cardShadow;

ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final isDark = brightness == Brightness.dark;
  final p = isDark ? BaiPalette.dark : BaiPalette.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.green,
    brightness: brightness,
    primary: p.green,
    onPrimary: Colors.white,
    surface: p.surface,
    onSurface: p.ink,
    error: p.overdueFg,
  );
  final radius = BorderRadius.circular(16);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    fontFamily: fontFamily,
    extensions: [p],
    textTheme: TextTheme(
      displaySmall: TextStyle(
        fontSize: 34,
        height: 1.15,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
        color: p.ink,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: p.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: p.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: p.ink,
      ),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: p.ink),
      bodySmall: TextStyle(fontSize: 12, height: 1.4, color: p.muted),
      labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: p.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: isDark ? p.green : p.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 54),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        backgroundColor: p.surface,
        minimumSize: const Size(48, 54),
        side: BorderSide(color: p.line),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.greenDeep,
        minimumSize: const Size(48, 44),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: TextStyle(color: p.muted),
      labelStyle: TextStyle(color: p.muted),
      floatingLabelStyle: TextStyle(color: p.greenDeep),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.green, width: 1.6),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.paidBg,
      showCheckmark: false,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected) ? p.paidBorder : p.line,
        ),
      ),
      labelStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: p.ink,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: p.paidFg,
      ),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.paidBg : p.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.paidFg : p.ink,
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => BorderSide(
            color: s.contains(WidgetState.selected) ? p.paidBorder : p.line,
          ),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.green : p.line,
      ),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.mint,
      surfaceTintColor: Colors.transparent,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? p.greenDeep : p.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.greenDeep : p.muted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? p.surface : p.ink,
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: isDark ? p.ink : Colors.white,
      ),
      actionTextColor: const Color(0xFF9FD8B0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.canvas,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(color: p.line, space: 1),
  );
}
