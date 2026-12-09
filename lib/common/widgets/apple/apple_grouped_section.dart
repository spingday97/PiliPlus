import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:material_ui/material_ui.dart';

class AppleGroupedSection extends StatelessWidget {
  const AppleGroupedSection({
    super.key,
    this.header,
    this.trailing,
    required this.children,
    this.margin = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    this.dividerIndent = 56.0,
  });

  final String? header;
  final Widget? trailing;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appleTokens;
    final colorScheme = ColorScheme.of(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(Divider(
          height: 0.5,
          thickness: 0.5,
          indent: dividerIndent,
          color: tokens.hairlineBorder,
        ));
      }
    }
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 6),
              child: Row(
                children: [
                  Text(
                    header!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  ?trailing,
                ],
              ),
            ),
          Material(
            color: tokens.cardBg,
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.cardRadius),
              side: BorderSide(color: tokens.hairlineBorder, width: 0.6),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: items),
          ),
        ],
      ),
    );
  }
}

class AppleGroupedRow extends StatelessWidget {
  const AppleGroupedRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.title,
    this.trailingText,
    this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final String title;
  final String? trailingText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 17, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            if (trailingText != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  trailingText!,
                  style: TextStyle(
                    fontSize: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}
