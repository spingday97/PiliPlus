import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/apple/apple_card.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/common/widgets/image/image_save.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/models_new/live/live_feed_index/card_data_list_item.dart';
import 'package:PiliPlus/models_new/live/live_feed_index/feedback.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/utils/extension/iterable_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

// 视频卡片 - 垂直布局
class LiveCardVApp extends StatelessWidget {
  final CardLiveItem item;
  final bool showFirstFrame;

  const LiveCardVApp({
    super.key,
    required this.item,
    this.showFirstFrame = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void onLongPress() => imageSaveDialog(
      title: item.title,
      cover: showFirstFrame ? item.systemCover : item.cover,
    );
    final isApple = Pref.appleStyleUi;
    final cardRadius = isApple ? context.appleTokens.cardRadius : 12.0;
    final cardBody = InkWell(
      onTap: () => PageUtils.toLiveRoom(item.roomid),
      onLongPress: onLongPress,
      onSecondaryTap: PlatformUtils.isMobile ? null : onLongPress,
      borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          AspectRatio(
            aspectRatio: Style.aspectRatio,
            child: LayoutBuilder(
              builder: (context, boxConstraints) {
                final coverStack = Stack(
                  clipBehavior: Clip.none,
                  children: [
                    NetworkImgLayer(
                      src: showFirstFrame ? item.systemCover : item.cover,
                      width: boxConstraints.maxWidth,
                      height: boxConstraints.maxHeight,
                      borderRadius: isApple ? BorderRadius.all(Radius.circular(cardRadius)) : BorderRadius.vertical(top: Radius.circular(cardRadius)),
                    ),
                    Positioned(left: 0, right: 0, bottom: 0, child: videoStat()),
                    if (isApple)
                      Positioned(
                        top: 7,
                        left: 7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF3B30),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(width: 5, height: 5, child: DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle))),
                              SizedBox(width: 3),
                              Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700, height: 1)),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
                return isApple ? ClipRRect(borderRadius: BorderRadius.circular(cardRadius), child: coverStack) : coverStack;
              },
            ),
          ),
          liveContent(theme),
        ],
      ),
    );
    return Stack(
      children: [
        isApple ? cardBody : Card(child: cardBody),
        if (!item.feedback.isNullOrEmpty)
          Positioned(
            right: -5,
            bottom: -2,
            width: 29,
            height: 29,
            child: IconButton(
              padding: .zero,
              onPressed: () {
                Widget actionButton(Reason r) => SearchText(
                  text: r.name!,
                  onTap: (_) async {
                    Get.back();
                    SmartDialog.showLoading(msg: '正在提交');
                    final res = await LiveHttp.liveFeedback(
                      item.roomid!,
                      r.id!,
                      r.idType!,
                    );
                    SmartDialog.dismiss();
                    if (res.isSuccess) {
                      SmartDialog.showToast('提交成功');
                    } else {
                      res.toast();
                    }
                  },
                );

                final feedback = item.feedback!;
                showDialog(
                  context: context,
                  builder: (context) {
                    return SimpleDialog(
                      contentPadding: const .fromLTRB(24, 16, 24, 19),
                      children: [
                        for (var i in feedback) ...[
                          const SizedBox(height: 5),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: i.title,
                                  style: theme.textTheme.titleMedium,
                                ),
                                TextSpan(
                                  text: '\n${i.subtitle}',
                                  style: TextStyle(
                                    color: theme.colorScheme.outline,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8.0,
                            runSpacing: 8.0,
                            children: i.reasons!.map(actionButton).toList(),
                          ),
                        ],
                        const Divider(),
                        Center(
                          child: FilledButton.tonal(
                            onPressed: Get.back,
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('取消'),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
              icon: Icon(
                isApple ? Icons.more_horiz_rounded : Icons.more_vert_outlined,
                size: 17,
                color: theme.colorScheme.outline,
              ),
            ),
          ),
      ],
    );
  }

  Widget liveContent(ThemeData theme) {
    final isApple = Pref.appleStyleUi;
    return Expanded(
      child: Padding(
        padding: isApple ? const EdgeInsets.fromLTRB(2, 6, 2, 2) : const EdgeInsets.fromLTRB(5, 8, 5, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: isApple ? MainAxisAlignment.start : MainAxisAlignment.spaceBetween,
          children: [
            Text(
              item.title.toString(),
              textAlign: TextAlign.start,
              style: isApple ? const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.25) : const TextStyle(letterSpacing: 0.3),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (isApple) const SizedBox(height: 3),
            Text(
              item.uname.toString(),
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: theme.textTheme.labelMedium!.fontSize,
                color: theme.colorScheme.outline,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget videoStat() {
    return Container(
      height: 50,
      padding: const EdgeInsets.only(top: 26, left: 10, right: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Colors.transparent, Colors.black54],
          tileMode: TileMode.mirror,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            item.areaName.toString(),
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
          if (item.watchedShow?.textLarge case final textLarge?)
            Text(
              textLarge,
              style: const TextStyle(fontSize: 11, color: Colors.white),
            ),
        ],
      ),
    );
  }
}
