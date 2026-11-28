import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

@immutable
class MeridianColors extends ThemeExtension<MeridianColors> {
  const MeridianColors({
    required this.canvas,
    required this.surface,
    required this.surfaceRecessed,
    required this.surfaceHover,
    required this.sidebarBg,
    required this.border,
    required this.borderStrong,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.accent,
    required this.accentSoft,
    required this.signalUp,
    required this.signalUpSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceRecessed;
  final Color surfaceHover;
  final Color sidebarBg;
  final Color border;
  final Color borderStrong;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color accent;
  final Color accentSoft;
  final Color signalUp;
  final Color signalUpSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;

  static const light = MeridianColors(
    canvas: Color(0xFFEEF2F6),
    surface: Color(0xFFFFFFFF),
    surfaceRecessed: Color(0xFFF5F7FA),
    surfaceHover: Color(0xFFE9EFF7),
    sidebarBg: Color(0xFFE5ECF3),
    border: Color(0xFFD5DFEA),
    borderStrong: Color(0xFFB8C7D9),
    inkPrimary: Color(0xFF0F172A),
    inkSecondary: Color(0xFF475569),
    inkMuted: Color(0xFF64748B),
    accent: Color(0xFF0F62FE),
    accentSoft: Color(0x1A0F62FE),
    signalUp: Color(0xFF059669),
    signalUpSoft: Color(0x1A059669),
    warning: Color(0xFFD97706),
    warningSoft: Color(0x1AD97706),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0x1ADC2626),
  );

  static const dark = MeridianColors(
    canvas: Color(0xFF0B111B),
    surface: Color(0xFF121B2A),
    surfaceRecessed: Color(0xFF0E1623),
    surfaceHover: Color(0xFF1A273C),
    sidebarBg: Color(0xFF0E1522),
    border: Color(0xFF223148),
    borderStrong: Color(0xFF33496B),
    inkPrimary: Color(0xFFF1F5F9),
    inkSecondary: Color(0xFF94A3B8),
    inkMuted: Color(0xFF64748B),
    accent: Color(0xFF3B82F6),
    accentSoft: Color(0x263B82F6),
    signalUp: Color(0xFF10B981),
    signalUpSoft: Color(0x2410B981),
    warning: Color(0xFFF59E0B),
    warningSoft: Color(0x24F59E0B),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0x24EF4444),
  );

  Color latencyColor(int? ms) {
    if (ms == null || ms <= 0) return inkMuted;
    if (ms < 130) return signalUp;
    if (ms < 280) return warning;
    return danger;
  }

  Color latencyBg(int? ms) {
    if (ms == null || ms <= 0) return surfaceRecessed;
    if (ms < 130) return signalUpSoft;
    if (ms < 280) return warningSoft;
    return dangerSoft;
  }

  @override
  MeridianColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceRecessed,
    Color? surfaceHover,
    Color? sidebarBg,
    Color? border,
    Color? borderStrong,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? accent,
    Color? accentSoft,
    Color? signalUp,
    Color? signalUpSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
  }) {
    return MeridianColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRecessed: surfaceRecessed ?? this.surfaceRecessed,
      surfaceHover: surfaceHover ?? this.surfaceHover,
      sidebarBg: sidebarBg ?? this.sidebarBg,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      signalUp: signalUp ?? this.signalUp,
      signalUpSoft: signalUpSoft ?? this.signalUpSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
    );
  }

  @override
  MeridianColors lerp(ThemeExtension<MeridianColors>? other, double t) {
    if (other is! MeridianColors) return this;
    return MeridianColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRecessed: Color.lerp(surfaceRecessed, other.surfaceRecessed, t)!,
      surfaceHover: Color.lerp(surfaceHover, other.surfaceHover, t)!,
      sidebarBg: Color.lerp(sidebarBg, other.sidebarBg, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      signalUp: Color.lerp(signalUp, other.signalUp, t)!,
      signalUpSoft: Color.lerp(signalUpSoft, other.signalUpSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
    );
  }
}

extension MeridianContextExt on BuildContext {
  MeridianColors get mc =>
      Theme.of(this).extension<MeridianColors>() ?? MeridianColors.light;
}

class MeridianTheme {
  static List<String> get _sansFallback => <String>[
        if (!kIsWeb && Platform.isMacOS) ...['.AppleSystemUIFont', 'PingFang SC'],
        if (!kIsWeb && Platform.isWindows) ...['Segoe UI', 'Microsoft YaHei UI'],
        'Noto Sans CJK SC',
        'sans-serif',
      ];

  static List<String> get monoFamilies => <String>[
        if (!kIsWeb && (Platform.isMacOS || Platform.isIOS)) 'SF Mono',
        'JetBrains Mono',
        'Menlo',
        'Consolas',
        'monospace',
      ];

  static TextStyle mono({
    double size = 12.5,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double height = 1.35,
  }) {
    return TextStyle(
      fontFamily: monoFamilies.first,
      fontFamilyFallback: monoFamilies,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle tabular({
    double size = 14,
    FontWeight weight = FontWeight.w600,
    Color? color,
    double height = 1.25,
  }) {
    return TextStyle(
      fontFamilyFallback: _sansFallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData build({required bool dark}) {
    final palette = dark ? MeridianColors.dark : MeridianColors.light;
    final brightness = dark ? Brightness.dark : Brightness.light;
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: palette.canvas,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.accent,
        onPrimary: Colors.white,
        secondary: palette.signalUp,
        onSecondary: Colors.white,
        error: palette.danger,
        onError: Colors.white,
        surface: palette.surface,
        onSurface: palette.inkPrimary,
      ),
    );

    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[palette],
      dividerColor: palette.border,
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceRecessed,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        hintStyle: TextStyle(color: palette.inkMuted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: palette.accent, width: 1.4),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.inkPrimary,
        contentTextStyle: TextStyle(color: palette.surface, fontSize: 13),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
