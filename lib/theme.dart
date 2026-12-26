import 'package:material_ui/material_ui.dart';

/// Warna Tetes, diukur dari video referensi.
class T {
  static const bg = Color(0xFF060409);
  static const surface = Color(0xFF17141C);
  static const surfaceHigh = Color(0xFF221E29);
  static const line = Color(0xFF2E2838);
  static const text = Color(0xFFF4F2F8);
  static const muted = Color(0xFF9B94A8);
  static const faint = Color(0xFF6E6779);
  static const ink = Color(0xFF14060A);

  static const orange = Color(0xFFF96626);
  static const pink = Color(0xFFFF2EA8);
  static const violet = Color(0xFFC03BF5);
  static const blue = Color(0xFF3D6BFF);
  static const lime = Color(0xFFB5FA46);
  static const mint = Color(0xFF3BE38B);
  static const red = Color(0xFFFD1E3D);
  static const redText = Color(0xFFFF7085);
  static const amber = Color(0xFFFFC145);

  /// Judul besar dua baris, seperti "Selamat datang".
  static const display = TextStyle(
    fontSize: 46,
    height: 0.98,
    fontWeight: FontWeight.w900,
    letterSpacing: -1.6,
    color: text,
  );
  static const h1 = TextStyle(
    fontSize: 22,
    height: 1.15,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    color: text,
  );
  static const h2 = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    color: text,
  );
  static const body = TextStyle(fontSize: 15, height: 1.45, color: text);
  static const small = TextStyle(fontSize: 13.5, height: 1.4, color: muted);
  static const tiny = TextStyle(fontSize: 12, height: 1.3, color: faint);

  static const pad = EdgeInsets.symmetric(horizontal: 24);
}

ThemeData buildTheme() {
  final r16 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: c, width: w),
  );
  const label = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
  );
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: T.bg,
    colorScheme: const ColorScheme.dark(
      primary: T.orange,
      onPrimary: T.ink,
      secondary: T.pink,
      onSecondary: T.ink,
      surface: T.surface,
      onSurface: T.text,
      error: T.redText,
      onError: T.ink,
    ).copyWith(outline: T.line, surfaceContainerHighest: T.surfaceHigh),
    appBarTheme: const AppBarTheme(
      backgroundColor: T.bg,
      foregroundColor: T.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: T.h1,
    ),
    dividerTheme: const DividerThemeData(color: T.line, space: 1, thickness: 1),
    iconTheme: const IconThemeData(color: T.text, size: 22),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: T.surface,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      labelStyle: const TextStyle(color: T.muted, fontSize: 15),
      floatingLabelStyle: const TextStyle(color: T.muted, fontSize: 13),
      hintStyle: const TextStyle(color: T.muted, fontSize: 15),
      counterStyle: T.tiny,
      prefixIconColor: T.faint,
      suffixIconColor: T.faint,
      border: field(Colors.transparent),
      enabledBorder: field(Colors.transparent),
      focusedBorder: field(T.orange, 1.4),
      errorBorder: field(T.redText),
      focusedErrorBorder: field(T.redText, 1.4),
      errorStyle: const TextStyle(color: T.redText, fontSize: 13),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: r16,
        textStyle: label,
        disabledBackgroundColor: T.surfaceHigh,
        disabledForegroundColor: T.faint,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        foregroundColor: T.text,
        side: const BorderSide(color: T.line, width: 1.2),
        shape: r16,
        textStyle: label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: T.orange,
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: T.orange,
      inactiveTrackColor: T.line,
      thumbColor: T.orange,
      overlayColor: Color(0x22F96626),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? T.ink : T.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? T.orange : T.surfaceHigh,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(T.line),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: T.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: T.h1,
      contentTextStyle: T.small,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: T.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: T.surfaceHigh,
      contentTextStyle: const TextStyle(color: T.text, fontSize: 14.5),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.all(16),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: T.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: T.orange.withValues(alpha: 0.18),
      height: 68,
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: T.muted),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 23,
          color: s.contains(WidgetState.selected) ? T.orange : T.muted,
        ),
      ),
    ),
  );
}
