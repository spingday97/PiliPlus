import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Lightweight translucent Apple surface for floating functional chrome.
/// Uses translucent elevated fill + 0.6dp hairline border (zero live BackdropFilter
/// GPU readback overhead over scrolling 2K+ feeds on Android).
class AppleGlassSurface extends StatelessWidget {
  const AppleGlassSurface({
    super.key,
    required this.child,
    required this.borderRadius,
    this.enableBlur = true,
    this.shadows,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final bool enableBlur;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appleTokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: borderRadius,
      side: BorderSide(color: tokens.glassBorder, width: 0.6),
    );
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: isDark ? const Color(0xEB1C1C1E) : const Color(0xF2FFFFFF),
          shape: shape,
          shadows: shadows,
        ),
        child: child,
      ),
    );
  }
}
