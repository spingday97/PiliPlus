import 'package:PiliPlus/common/widgets/modern_icons.dart';
import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/pages/dynamics_repost/view.dart';
import 'package:PiliPlus/utils/neu_style.dart';
import 'package:PiliPlus/common/widgets/apple_icons.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/request_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

class ActionPanel extends StatelessWidget {
  const ActionPanel({
    super.key,
    required this.item,
  });
  final DynamicItemModel item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final outline = theme.colorScheme.outline;
    final moduleStat = item.modules.moduleStat!;
    final forward = moduleStat.forward!;
    final comment = moduleStat.comment!;
    final like = moduleStat.like!;
    final btnStyle = TextButton.styleFrom(
      tapTargetSize: .padded,
      padding: const EdgeInsets.symmetric(horizontal: 15),
      foregroundColor: outline,
    );
    final isDark = theme.brightness == Brightness.dark;
    final useModernIcons = Pref.modernCardUi || NeuStyle.enabled;
    Widget wrapNeu(Widget child, {bool isLiked = false}) => NeuStyle.enabled ? Container(margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), padding: const EdgeInsets.symmetric(vertical: 4), decoration: isLiked ? NeuStyle.inset(isDark: isDark, radius: 14) : NeuStyle.raised(isDark: isDark, radius: 14, blur: 6, offset: 2.5), child: child) : (Pref.modernCardUi && isLiked ? Container(margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), padding: const EdgeInsets.symmetric(vertical: 4), decoration: BoxDecoration(color: primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)), child: child) : child);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        Expanded(
          child:wrapNeu( Builder(
            builder: (context) {
              return TextButton.icon(
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => RepostPanel(
                    item: item,
                    onSuccess: () {
                      int count = forward.count ?? 0;
                      forward.count = count + 1;
                      if (context.mounted) {
                        (context as Element?)?.markNeedsBuild();
                      }
                    },
                    replyInfo: item.basic?.replyInfo,
                    mentionItem: item.modules.moduleAuthor?.mentionItem,
                  ),
                ),
                icon: Icon(
                (Pref.appleStyleUi || Pref.modernCardUi) ? (Pref.appleStyleUi ? AppleIcons.share : ModernIcons.share) : (useModernIcons ? Icons.repeat_rounded : FontAwesomeIcons.shareFromSquare),
                  size: 16,
                  color: outline,
                  semanticLabel: "转发",
                ),
                style: btnStyle,
                label: Text(
                  forward.count != null
                      ? NumUtils.numFormat(forward.count)
                      : '转发',
                ),
              );
            },
          )),
        ),
        Expanded(
          child:wrapNeu( TextButton.icon(
            onPressed: () => PageUtils.pushDynDetail(
              item,
              isPush: true,
              viewComment: true,
            ),
            icon: Icon(
           (Pref.appleStyleUi || Pref.modernCardUi) ? (Pref.appleStyleUi ? AppleIcons.comment : ModernIcons.comment) : (useModernIcons ? Icons.chat_bubble_outline_rounded : FontAwesomeIcons.comment),
              size: 16,
              color: outline,
              semanticLabel: "评论",
            ),
            style: btnStyle,
            label: Text(
              comment.count != null ? NumUtils.numFormat(comment.count) : '评论',
            ),
          )),
        ),
        Expanded(
          child:wrapNeu( isLiked: like.status == true, Builder(
            builder: (context) {
              final IconData icon;
              final Color color;
              final String label;
              if (like.status ?? false) {
                icon = (Pref.appleStyleUi || Pref.modernCardUi) ? (Pref.appleStyleUi ? AppleIcons.likeFill : ModernIcons.likeFill) : (useModernIcons ? Icons.thumb_up_rounded : FontAwesomeIcons.solidThumbsUp);
                color = primary;
                label = '已赞';
              } else {
                icon = (Pref.appleStyleUi || Pref.modernCardUi) ? (Pref.appleStyleUi ? AppleIcons.like : ModernIcons.like) : (useModernIcons ? Icons.thumb_up_outlined : FontAwesomeIcons.thumbsUp);
                color = outline;
                label = '点赞';
              }
              final likeIcon = Icon(
                icon,
                size: 16,
                color: color,
                semanticLabel: label,
              );
              return TextButton.icon(
                onPressed: () => RequestUtils.onLikeDynamic(
                  item,
                  likeIcon.color == primary,
                  () {
                    if (context.mounted) {
                      (context as Element?)?.markNeedsBuild();
                    }
                  },
                ),
                icon: likeIcon,
                style: btnStyle,
                label: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Text(
                    like.count != null ? NumUtils.numFormat(like.count) : '点赞',
                    key: ValueKey<int?>(like.count),
                    style: TextStyle(color: like.status! ? primary : outline),
                  ),
                ),
              );
            },
          )),
        ),
      ],
    );
  }
}
