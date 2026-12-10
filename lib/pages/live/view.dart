import 'package:PiliPlus/utils/neu_style.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:PiliPlus/common/skeleton/video_card_v.dart';
import 'package:PiliPlus/common/sliver_single_child_delegate.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/button/icon_button.dart';
import 'package:PiliPlus/common/widgets/button/more_btn.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/common/widgets/sliver/sliver_pinned_header.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/live/live_feed_index/card_data_list_item.dart';
import 'package:PiliPlus/models_new/live/live_feed_index/card_list.dart';
import 'package:PiliPlus/pages/live/controller.dart';
import 'package:PiliPlus/pages/live/widgets/live_item_app.dart';
import 'package:PiliPlus/pages/live/widgets/sliver_pinned_header.dart';
import 'package:PiliPlus/pages/live_area/view.dart';
import 'package:PiliPlus/pages/live_follow/view.dart';
import 'package:PiliPlus/pages/search/widgets/search_text.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class LivePage extends StatefulWidget {
  const LivePage({super.key});

  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage>
    with AutomaticKeepAliveClientMixin {
  final LiveController controller = Get.put(LiveController());
  late TextScaler textScaler;
  late ColorScheme colorScheme;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    textScaler = MediaQuery.textScalerOf(context);
    colorScheme = ColorScheme.of(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Container(
      clipBehavior: Clip.hardEdge,
      margin: const EdgeInsets.symmetric(horizontal: Style.safeSpace),
      decoration: const BoxDecoration(borderRadius: Style.mdRadius),
      child: refreshIndicator(
        key: controller.refreshKey,
        onRefresh: controller.onRefresh,
        child: CustomScrollView(
          controller: controller.scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            Obx(() => _buildTop(controller.topState.value)),
            Obx(() => _buildBody(controller.loadingState.value)),
            const SliverPadding(padding: .only(bottom: 100)),
          ],
        ),
      ),
    );
  }

  Widget _buildTop(Pair<LiveCardList?, LiveCardList?> data) {
    final list = data.second?.cardData?.areaEntranceV3?.list;
    if (list == null) return const SliverToBoxAdapter();

    final areaHeight = 10.0 + textScaler.scale(14);
    final area = _buildLiveArea(list, areaHeight);

    final follow = data.first;
    if (follow != null) {
      return LiveSliverPinnedHeader(
        areaHeight: areaHeight + 16 /* padding */,
        backgroundColor: Pref.appleStyleUi ? context.appleTokens.canvasBg : colorScheme.surface,
        callback: controller.onTopHeightChanged,
        child: Column(
          children: [..._buildFollowList(follow), area],
        ),
      );
    }

    controller.onTopHeightChanged(0.0);
    return SliverPinnedHeader(
      backgroundColor: Pref.appleStyleUi ? context.appleTokens.canvasBg : colorScheme.surface,
      child: area,
    );
  }

  Widget _buildLiveArea(List<CardLiveItem> list, double areaHeight) {
    return Padding(
      padding: const .symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              // 10+14*textScaler
              height: areaHeight,
              child: Obx(() {
                final areaIndex = controller.areaIndex.value;
                return ListView.separated(
                  scrollDirection: .horizontal,
                  padding: const .only(right: 8),
                  physics: const AlwaysScrollableScrollPhysics(),
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final isFirst = index == 0;
                    late final item = list[index - 1];
                    final isCurr = index == areaIndex;
                    if (Pref.appleStyleUi) {
                      final tokens = context.appleTokens;
                      return GestureDetector(
                        onTap: () => controller.onSelectArea(index, isFirst ? null : item),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: isCurr ? colorScheme.onSurface : tokens.cardBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isCurr ? Colors.transparent : tokens.hairlineBorder,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            isFirst ? '推荐' : item.title!,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1,
                              fontWeight: isCurr ? FontWeight.w600 : FontWeight.w500,
                              color: isCurr ? colorScheme.surface : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      );
                    }
                    if (Pref.modernCardUi && !NeuStyle.enabled) {
                      return GestureDetector(
                        onTap: () => controller.onSelectArea(index, isFirst ? null : item),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                          decoration: BoxDecoration(
                            color: isCurr ? colorScheme.primaryContainer : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isFirst ? '推荐' : item.title!,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1,
                              fontWeight: isCurr ? FontWeight.w600 : FontWeight.w500,
                              color: isCurr ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      );
                    }
                    return SearchText(
                      height: 1,
                      fontSize: 14,
                      padding: const .symmetric(horizontal: 8, vertical: 5),
                      text: isFirst ? '推荐' : item.title!,
                      bgColor: isCurr
                          ? colorScheme.secondaryContainer
                          : Colors.transparent,
                      textColor: isCurr
                          ? colorScheme.onSecondaryContainer
                          : null,
                      onTap: (_) => controller.onSelectArea(
                        index,
                        isFirst ? null : item,
                      ),
                    );
                  },
                  itemCount: list.length + 1,
                );
              }),
            ),
          ),
          const SizedBox(width: 6),
          if (Pref.appleStyleUi || (Pref.modernCardUi && !NeuStyle.enabled))
            Builder(
              builder: (context) {
                final isApple = Pref.appleStyleUi;
                final tokens = isApple ? context.appleTokens : null;
                final activeClr = isApple ? tokens!.accent : colorScheme.primary;
                final bgClr = isApple ? tokens!.cardBg : colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);
                final bdClr = isApple ? tokens!.hairlineBorder : colorScheme.outline.withValues(alpha: 0.14);
                Widget segBtn({required String tooltip, required IconData icon, required VoidCallback onTap, bool active = false}) => Tooltip(
                  message: tooltip,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 30,
                      height: 28,
                      child: Icon(icon, size: 16, color: active ? activeClr : colorScheme.onSurfaceVariant),
                    ),
                  ),
                );
                return Container(
                  height: 28,
                  decoration: BoxDecoration(
                    color: bgClr,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: bdClr, width: 0.6),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      segBtn(
                        tooltip: '切换${controller.showFirstFrame ? '封面' : '首帧'}',
                        icon: controller.showFirstFrame ? Icons.video_file_outlined : Icons.photo_outlined,
                        active: controller.showFirstFrame,
                        onTap: () {
                          controller.showFirstFrame = !controller.showFirstFrame;
                          setState(() {});
                        },
                      ),
                      Container(width: 0.5, height: 14, color: bdClr),
                      segBtn(
                        tooltip: '游戏赛事',
                        icon: Icons.sports_esports_outlined,
                        onTap: () => Get.toNamed(
              '/webview',
              parameters: {
                'uaType': 'mob',
                'url':
                    'https://www.bilibili.com/h5/match/data/home?navhide=1&${ThemeUtils.themeUrl(colorScheme.isDark)}',
              },
            ),
          ),
                      Container(width: 0.5, height: 14, color: bdClr),
                      segBtn(
                        tooltip: '全部标签',
                        icon: Icons.grid_view_rounded,
                        onTap: () => Get.to(const LiveAreaPage()),
                      ),
                    ],
                  ),
                );
              },
            )
          else ...[
          iconButton(
            size: 26,
            iconSize: 18,
            context: context,
            tooltip: '切换${controller.showFirstFrame ? '封面' : '首帧'}',
            icon: controller.showFirstFrame
                ? const Icon(MdiIcons.alphaFBox)
                : const Icon(MdiIcons.image),
            onPressed: () {
              controller.showFirstFrame = !controller.showFirstFrame;
              setState(() {});
            },
          ),
          const SizedBox(width: 8),
          iconButton(
            size: 26,
            iconSize: 16,
            context: context,
            tooltip: '游戏赛事',
            icon: const Icon(Icons.gamepad),
            onPressed: () => Get.toNamed(
              '/webview',
              parameters: {
                'uaType': 'mob',
                'url':
                    'https://www.bilibili.com/h5/match/data/home?navhide=1&${ThemeUtils.themeUrl(colorScheme.isDark)}',
              },
            ),
          ),
          const SizedBox(width: 8),
          iconButton(
            size: 26,
            iconSize: 16,
            context: context,
            tooltip: '全部标签',
            icon: const Icon(Icons.widgets),
            onPressed: () => Get.to(const LiveAreaPage()),
          ),
          ],
        ],
      ),
    );
  }

  late final gridDelegate = SliverGridDelegateWithExtentAndRatio(
    mainAxisSpacing: Style.cardSpace,
    crossAxisSpacing: Style.cardSpace,
    maxCrossAxisExtent: Grid.smallCardWidth,
    childAspectRatio: Style.aspectRatio,
    mainAxisExtent: textScaler.scale(Pref.appleStyleUi ? 62 : 90),
  );

  Widget _buildBody(LoadingState<List?> loadingState) {
    return switch (loadingState) {
      Loading() => SliverPadding(
        padding: const .only(top: Style.cardSpace),
        sliver: SliverGrid(
          gridDelegate: gridDelegate,
          delegate: const SliverSingleChildDelegate(
            child: VideoCardVSkeleton(),
            count: 10,
          ),
        ),
      ),
      Success(:final response) => SliverMainAxisGroup(
        slivers: [
          if (controller.newTags case final newTags? when newTags.isNotEmpty)
            SliverPinnedHeader(
              backgroundColor: Pref.appleStyleUi ? context.appleTokens.canvasBg : colorScheme.surface,
              child: SizedBox(
                // 8+10+13*textScaler
                height: 18.0 + textScaler.scale(13),
                child: Obx(() {
                  final tagIndex = controller.tagIndex.value;
                  return ListView.separated(
                    scrollDirection: .horizontal,
                    padding: const .only(bottom: 8),
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemBuilder: (context, index) {
                      final item = newTags[index];
                      final isCurr = index == tagIndex;
                      if (Pref.appleStyleUi) {
                        final tokens = context.appleTokens;
                        return GestureDetector(
                          onTap: () => controller.onSelectTag(index, item.sortType),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
                            decoration: BoxDecoration(
                              color: isCurr ? colorScheme.onSurface : tokens.cardBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isCurr ? Colors.transparent : tokens.hairlineBorder,
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              item.name!,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1,
                                fontWeight: isCurr ? FontWeight.w600 : FontWeight.w500,
                                color: isCurr ? colorScheme.surface : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }
                      return SearchText(
                        height: 1,
                        fontSize: 13,
                        padding: const .symmetric(horizontal: 8, vertical: 5),
                        text: item.name!,
                        bgColor: isCurr
                            ? colorScheme.secondaryContainer
                            : Colors.transparent,
                        textColor: isCurr
                            ? colorScheme.onSecondaryContainer
                            : null,
                        onTap: (value) =>
                            controller.onSelectTag(index, item.sortType),
                      );
                    },
                    itemCount: newTags.length,
                  );
                }),
              ),
            ),
          response != null && response.isNotEmpty
              ? SliverGrid.builder(
                  gridDelegate: gridDelegate,
                  itemBuilder: (context, index) {
                    if (index == response.length - 1) {
                      controller.onLoadMore();
                    }
                    final item = response[index];
                    if (item is LiveCardList) {
                      return LiveCardVApp(
                        item: item.cardData!.smallCardV1!,
                        showFirstFrame: controller.showFirstFrame,
                      );
                    }
                    return LiveCardVApp(
                      item: item,
                      showFirstFrame: controller.showFirstFrame,
                    );
                  },
                  itemCount: response.length,
                )
              : HttpError(onReload: controller.onReload),
        ],
      ),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: controller.onReload,
      ),
    };
  }

  Iterable<Widget> _buildFollowList(LiveCardList item) sync* {
    final totalCount = item.cardData?.myIdolV1?.extraInfo?.totalCount ?? 0;
    final list = item.cardData?.myIdolV1?.list;
    final hasFollow = list != null && list.isNotEmpty;
    yield Padding(
      padding: hasFollow
          ? const .symmetric(vertical: 8.0)
          : const .only(top: 8),
      child: Row(
        mainAxisAlignment: .spaceBetween,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: '我的关注  '),
                TextSpan(
                  text: totalCount.toString(),
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.primary,
                  ),
                ),
                TextSpan(
                  text: '人正在直播',
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
          moreTextButton(
            onTap: () => Get.to(const LiveFollowPage()),
            color: colorScheme.outline,
          ),
        ],
      ),
    );
    if (hasFollow) {
      yield _buildFollowBody(list, totalCount);
    }
  }

  Widget _buildFollowBody(
    List<CardLiveItem> followList,
    int totalCount,
  ) {
    final listLength = followList.length;
    if (Pref.appleStyleUi) {
      final tokens = context.appleTokens;
      return SizedBox(
        height: 142,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          controller: controller.followController,
          padding: const EdgeInsets.fromLTRB(0, 4, 8, 4),
          physics: const AlwaysScrollableScrollPhysics(),
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemCount: totalCount > listLength ? listLength + 1 : listLength,
          itemBuilder: (context, index) {
            if (index == listLength) {
              return Center(
                child: GestureDetector(
                  onTap: () => Get.to(const LiveFollowPage()),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tokens.cardBg,
                      border: Border.all(color: tokens.hairlineBorder, width: 0.5),
                    ),
                    child: Icon(Icons.keyboard_arrow_right, color: colorScheme.onSurfaceVariant),
                  ),
                ),
              );
            }
            final item = followList[index];
            final coverUrl = (item.cover?.isNotEmpty == true) ? item.cover : ((item.systemCover?.isNotEmpty == true) ? item.systemCover : item.face);
            return GestureDetector(
              onTap: () => PageUtils.toLiveRoom(item.roomid),
              onLongPress: () {
                Feedback.forLongPress(context);
                Get.toNamed('/member?mid=${item.uid}');
              },
              child: SizedBox(
                width: 162,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        children: [
                          NetworkImgLayer(src: coverUrl, width: 162, height: 92),
                          Positioned(
                            top: 6,
                            left: 6,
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
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        NetworkImgLayer(type: .avatar, width: 18, height: 18, src: item.face),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.uname ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: colorScheme.onSurface),
                          ),
                        ),
                      ],
                    ),
                    if (item.title?.isNotEmpty == true)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          item.title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }
    return SizedBox(
      // 3+4+45+6+2+12*textScaler
      height: 60.0 + textScaler.scale(12),
      child: CustomScrollView(
        scrollDirection: Axis.horizontal,
        controller: controller.followController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFixedExtentList.builder(
            itemExtent: 70,
            itemCount: totalCount > listLength ? listLength + 1 : listLength,
            itemBuilder: (context, index) {
              if (index == listLength) {
                return Align(
                  alignment: const Alignment(0, -0.3),
                  child: GestureDetector(
                    onTap: () => Get.to(const LiveFollowPage()),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: .circle,
                        color: colorScheme.onInverseSurface,
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_right,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }
              final item = followList[index];
              return Padding(
                padding: const .only(right: 5),
                child: SizedBox(
                  width: 65,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => PageUtils.toLiveRoom(item.roomid),
                    onLongPress: () {
                      Feedback.forLongPress(context);
                      Get.toNamed('/member?mid=${item.uid}');
                    },
                    onSecondaryTap: PlatformUtils.isMobile
                        ? null
                        : () => Get.toNamed('/member?mid=${item.uid}'),
                    child: Column(
                      spacing: 6,
                      mainAxisSize: .min,
                      children: [
                        Container(
                          padding: const .all(2),
                          decoration: BoxDecoration(
                            border: Border.all(
                              width: 1.5,
                              color: colorScheme.primary,
                              strokeAlign: BorderSide.strokeAlignInside,
                            ),
                            shape: .circle,
                          ),
                          child: NetworkImgLayer(
                            type: .avatar,
                            width: 45,
                            height: 45,
                            src: item.face,
                          ),
                        ),
                        Text(
                          item.uname!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, height: 1),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
