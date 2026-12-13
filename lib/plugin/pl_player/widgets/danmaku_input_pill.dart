import 'package:PiliPlus/common/widgets/apple_icons.dart';
import 'package:material_ui/material_ui.dart';

class DanmakuInputPill extends StatelessWidget {
  const DanmakuInputPill({
    super.key,
    required this.onTap,
    this.hintText = '发条弹幕...',
  });

  final VoidCallback onTap;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 44) {
return const SizedBox.shrink();
        }
        final showText = constraints.maxWidth >= 96;
        return Align(
alignment: Alignment.centerLeft,
child: ConstrainedBox(
  constraints: const BoxConstraints(maxWidth: 210),
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Material(
      color: const Color(0x33000000),
      shape: StadiumBorder(
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.28),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: showText ? 12 : 8,
            vertical: 5,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                AppleIcons.resolve(Icons.comment_outlined),
                size: 15,
                color: Colors.white.withValues(alpha: 0.9),
              ),
              if (showText) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    hintText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  ),
),
        );
      },
    );
  }
}
