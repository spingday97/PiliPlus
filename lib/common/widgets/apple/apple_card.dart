import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Lightweight Apple HIG content card: zero elevation, 0.6dp hairline border,
/// 14dp continuous radius, Clip.antiAlias. Zero GPU shadow passes on scrolling feeds.
class AppleCard extends StatelessWidget {
  const AppleCard({
    super.key,
    required this.child,
    this.radius,
  });

  final Widget child;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appleTokens;
    final r = radius ?? tokens.cardRadius;
    return Material(
      color: tokens.cardBg,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(r),
        side: BorderSide(color: tokens.hairlineBorder, width: 0.6),
      ),
      child: child,
    );
  }
}
