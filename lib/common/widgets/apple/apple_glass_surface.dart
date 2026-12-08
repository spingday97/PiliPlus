import 'dart:ui' show ImageFilter;

import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Lightweight Liquid Glass surface for floating functional chrome.
/// Tuned for Android 12 / Snapdragon 855 @ 2K: sigma=12 inside RepaintBoundary,
/// automatically falls back to opaque elevated surface under highContrast or disableAnimations.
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
    final skipBlur = !enableBlur ||
        MediaQuery.highContrastOf(context) ||
        MediaQuery.disableAnimationsOf(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: borderRadius,
      side: BorderSide(color: tokens.glassBorder, width: 0.6),
    );
    final box = DecoratedBox(
      decoration: ShapeDecoration(
        color: skipBlur ? tokens.elevatedBg : tokens.glassBg,
        shape: shape,
        shadows: shadows,
      ),
      child: child,
    );
    if (skipBlur) return box;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          shadows: shadows,
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: tokens.glassBlurSigma,
              sigmaY: tokens.glassBlurSigma,
            ),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: tokens.glassBg,
                shape: shape,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
