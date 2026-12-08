import 'package:material_ui/material_ui.dart';

class AppleDesignTokens extends ThemeExtension<AppleDesignTokens> {
  const AppleDesignTokens({
    required this.canvasBg,
    required this.cardBg,
    required this.elevatedBg,
    required this.groupedTrackBg,
    required this.glassBg,
    required this.glassBorder,
    required this.hairlineBorder,
    required this.accent,
    this.cardRadius = 14.0,
    this.sheetRadius = 24.0,
    this.glassBlurSigma = 12.0,
  });

  final Color canvasBg;
  final Color cardBg;
  final Color elevatedBg;
  final Color groupedTrackBg;
  final Color glassBg;
  final Color glassBorder;
  final Color hairlineBorder;
  final Color accent;
  final double cardRadius;
  final double sheetRadius;
  final double glassBlurSigma;

  static const light = AppleDesignTokens(
    canvasBg: Color(0xFFF2F2F7),
    cardBg: Color(0xFFFFFFFF),
    elevatedBg: Color(0xFFFFFFFF),
    groupedTrackBg: Color(0xFFE5E5EA),
    glassBg: Color(0xD4FFFFFF),
    glassBorder: Color(0x18000000),
    hairlineBorder: Color(0x12000000),
    accent: Color(0xFFE54B78),
  );

  static const dark = AppleDesignTokens(
    canvasBg: Color(0xFF0B0C10),
    cardBg: Color(0xFF1C1C1E),
    elevatedBg: Color(0xFF242428),
    groupedTrackBg: Color(0xFF1C1C1E),
    glassBg: Color(0xCC1C1C1E),
    glassBorder: Color(0x24FFFFFF),
    hairlineBorder: Color(0x18FFFFFF),
    accent: Color(0xFFFB7299),
  );

  static const pureBlack = AppleDesignTokens(
    canvasBg: Color(0xFF000000),
    cardBg: Color(0xFF141416),
    elevatedBg: Color(0xFF1C1C1E),
    groupedTrackBg: Color(0xFF141416),
    glassBg: Color(0xD4141416),
    glassBorder: Color(0x24FFFFFF),
    hairlineBorder: Color(0x1AFFFFFF),
    accent: Color(0xFFFB7299),
  );

  static AppleDesignTokens resolve({required bool isDark, bool isPureBlack = false}) {
    if (!isDark) return light;
    return isPureBlack ? pureBlack : dark;
  }

  @override
  AppleDesignTokens copyWith({
    Color? canvasBg,
    Color? cardBg,
    Color? elevatedBg,
    Color? groupedTrackBg,
    Color? glassBg,
    Color? glassBorder,
    Color? hairlineBorder,
    Color? accent,
    double? cardRadius,
    double? sheetRadius,
    double? glassBlurSigma,
  }) {
    return AppleDesignTokens(
      canvasBg: canvasBg ?? this.canvasBg,
      cardBg: cardBg ?? this.cardBg,
      elevatedBg: elevatedBg ?? this.elevatedBg,
      groupedTrackBg: groupedTrackBg ?? this.groupedTrackBg,
      glassBg: glassBg ?? this.glassBg,
      glassBorder: glassBorder ?? this.glassBorder,
      hairlineBorder: hairlineBorder ?? this.hairlineBorder,
      accent: accent ?? this.accent,
      cardRadius: cardRadius ?? this.cardRadius,
      sheetRadius: sheetRadius ?? this.sheetRadius,
      glassBlurSigma: glassBlurSigma ?? this.glassBlurSigma,
    );
  }

  @override
  AppleDesignTokens lerp(ThemeExtension<AppleDesignTokens>? other, double t) {
    if (other is! AppleDesignTokens) return this;
    return AppleDesignTokens(
      canvasBg: Color.lerp(canvasBg, other.canvasBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      elevatedBg: Color.lerp(elevatedBg, other.elevatedBg, t)!,
      groupedTrackBg: Color.lerp(groupedTrackBg, other.groupedTrackBg, t)!,
      glassBg: Color.lerp(glassBg, other.glassBg, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      hairlineBorder: Color.lerp(hairlineBorder, other.hairlineBorder, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      cardRadius: cardRadius,
      sheetRadius: sheetRadius,
      glassBlurSigma: glassBlurSigma,
    );
  }
}

extension AppleTokensBuildContext on BuildContext {
  AppleDesignTokens get appleTokens {
    final theme = Theme.of(this);
    return theme.extension<AppleDesignTokens>() ??
        AppleDesignTokens.resolve(isDark: theme.brightness == Brightness.dark);
  }
}
