import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// FuelWise's visual language — "night drive".
///
/// Deep ink background with a slow teal glow behind it, translucent glass
/// cards, and numbers treated as the main event: large, tight, tabular, so a
/// column of figures lines up and a glance from the driver's seat lands on the
/// number and not the chrome. One accent ramp (mint → sky) carries efficiency,
/// amber carries money, rose carries trouble. Nothing else gets a colour.
class Fw {
  Fw._();

  // ---- ink ----
  static const ink = Color(0xFF05080C);
  static const inkTop = Color(0xFF0A1018);
  static const glass = Color(0x12FFFFFF);
  static const glassHi = Color(0x1AFFFFFF);
  static const hairline = Color(0x1FFFFFFF);
  static const hairlineHi = Color(0x38FFFFFF);

  // ---- accents ----
  static const mint = Color(0xFF7DF5DF);
  static const teal = Color(0xFF2DD4BF);
  static const cyan = Color(0xFF22D3EE);
  static const sky = Color(0xFF0EA5E9);
  static const amber = Color(0xFFFBBF24);
  static const orange = Color(0xFFF97316);
  static const rose = Color(0xFFFB7185);
  static const violet = Color(0xFFA78BFA);

  // ---- type ----
  static const text = Color(0xFFE9F2F5);
  static const dim = Color(0xFF93A8B4);
  static const faint = Color(0xFF5F727C);

  // ---- shape ----
  static const radius = 26.0;
  static const radiusSm = 16.0;
  static const gap = 14.0;
  /// What the system is occupying at the bottom of the screen right now: the
  /// gesture bar, or the three-button navigation bar, and zero while the
  /// keyboard has taken that space over (unlike `viewPadding`, which keeps
  /// reporting the bar that is now hidden behind the keyboard). Every bottom
  /// edge in the app goes through this — it is the one number Android draws
  /// over if you forget it.
  static double bottomInset(BuildContext context) =>
      MediaQuery.of(context).padding.bottom;

  /// Page padding for a tab's scroll view: room for the floating nav bar, the
  /// pump button that overlaps it, and the system bar underneath them both.
  static EdgeInsets pagePad(BuildContext context) =>
      EdgeInsets.fromLTRB(16, 8, 16, 116 + bottomInset(context));

  // ---- motion ----
  static const fast = Duration(milliseconds: 220);
  static const med = Duration(milliseconds: 460);
  static const slow = Duration(milliseconds: 1100);

  // ---- gradients ----
  static const accent = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [mint, sky],
  );
  static const warm = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [amber, orange],
  );
  static const sheet = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x16FFFFFF), Color(0x08FFFFFF)],
  );

  /// Big figures. Tabular so digits never shift width as a value animates.
  static TextStyle display(
    double size, {
    Color color = text,
    FontWeight weight = FontWeight.w700,
  }) =>
      TextStyle(
        fontSize: size,
        height: 1.0,
        fontWeight: weight,
        color: color,
        letterSpacing: -size * 0.032,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static const label = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    color: faint,
    letterSpacing: 1.2,
  );

  static const title = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: text,
    letterSpacing: -0.2,
  );

  static const body = TextStyle(fontSize: 13.5, color: dim, height: 1.45);

  static const small = TextStyle(fontSize: 12, color: faint, height: 1.35);

  static List<BoxShadow> lift([double strength = 1]) => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.38 * strength),
          blurRadius: 28 * strength,
          offset: Offset(0, 12 * strength),
        ),
      ];

  static List<BoxShadow> glow(Color c, [double strength = 1]) => [
        BoxShadow(
          color: c.withValues(alpha: 0.34 * strength),
          blurRadius: 30 * strength,
          spreadRadius: -6,
        ),
      ];

  static ThemeData theme() {
    final base = ColorScheme.fromSeed(
      seedColor: teal,
      brightness: Brightness.dark,
    );
    final scheme = base.copyWith(
      primary: teal,
      onPrimary: const Color(0xFF00201C),
      primaryContainer: const Color(0xFF123B3A),
      onPrimaryContainer: mint,
      secondary: cyan,
      onSecondary: const Color(0xFF00201C),
      tertiary: amber,
      surface: const Color(0xFF0A1016),
      onSurface: text,
      onSurfaceVariant: dim,
      surfaceContainerLowest: const Color(0xFF05080C),
      surfaceContainerLow: const Color(0xFF090F15),
      surfaceContainer: const Color(0xFF0D141C),
      surfaceContainerHigh: const Color(0xFF121B24),
      surfaceContainerHighest: const Color(0xFF17222D),
      outline: const Color(0xFF3C4A55),
      outlineVariant: const Color(0xFF212D37),
      error: rose,
      onError: const Color(0xFF3F0A14),
    );

    // Only component themes whose names already end in ...Data are set here;
    // everything else is styled at the widget, which keeps this file from
    // breaking when Flutter renames a theme class.
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: ink,
      canvasColor: ink,
      splashColor: teal.withValues(alpha: 0.10),
      highlightColor: teal.withValues(alpha: 0.06),
      iconTheme: const IconThemeData(color: dim, size: 22),
      dividerTheme: const DividerThemeData(
        color: hairline,
        thickness: 1,
        space: 28,
      ),
      textTheme: const TextTheme(
        titleLarge: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: text,
            letterSpacing: -0.5),
        titleMedium: title,
        titleSmall: TextStyle(
            fontSize: 14, fontWeight: FontWeight.w700, color: text),
        bodyMedium: body,
        bodySmall: small,
        labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: glass,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: const TextStyle(color: faint),
        labelStyle: const TextStyle(color: dim, fontSize: 14),
        floatingLabelStyle: const TextStyle(color: teal, fontSize: 14),
        suffixStyle: const TextStyle(color: faint),
        helperStyle: small,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: const BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: const BorderSide(color: teal, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: const BorderSide(color: rose),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSm),
          borderSide: const BorderSide(color: rose, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: teal,
          foregroundColor: const Color(0xFF00201C),
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusSm)),
          textStyle:
              const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: hairlineHi),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusSm)),
          textStyle:
              const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: teal,
          textStyle:
              const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF0B1219),
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0x33FFFFFF),
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF17222D),
        contentTextStyle: const TextStyle(color: text, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSm)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: teal,
        linearTrackColor: hairline,
        circularTrackColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? const Color(0xFF00201C) : dim),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? teal : glassHi),
        trackOutlineColor:
            WidgetStateProperty.resolveWith((s) =>
                s.contains(WidgetState.selected) ? teal : hairlineHi),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: dim,
        textColor: text,
        titleTextStyle:
            TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: text),
        subtitleTextStyle: small,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: const Color(0xFF17222D),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(color: text, fontSize: 12),
      ),
    );
  }
}
