import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/fav_type.dart';
import 'package:PiliPlus/pages/fav/article/controller.dart';
import 'package:PiliPlus/pages/fav/cheese/controller.dart';
import 'package:PiliPlus/pages/fav/topic/controller.dart';
import 'package:PiliPlus/pages/fav/video/controller.dart';
import 'package:PiliPlus/pages/fav_folder_sort/view.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';

class FavPage extends StatefulWidget {
  const FavPage({super.key});

  @override
  State<FavPage> createState() => _FavPageState();
}

class _FavPageState extends State<FavPage> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final FavController _favController = Get.put(FavController());
  late final RxBool _showVideoFavMenu;

  void listener() {
    _showVideoFavMenu.value = _tabController.index == 0;
  }

  @override
  void initState() {
    super.initState();
    int initialIndex = Get.arguments is int ? Get.arguments as int : 0;
    _showVideoFavMenu = (initialIndex == 0).obs;
    _tabController = TabController(
      length: FavTabType.values.length,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController.addListener(listener);
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(listener)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isApple = Pref.appleStyleUi;
    final tokens = isApple ? context.appleTokens : null;
    return SimpleScaffold(
      backgroundColor: isApple ? tokens!.canvasBg : null,
      appBar: AppBar(
        backgroundColor: isApple ? tokens!.canvasBg : null,
        scrolledUnderElevation: isApple ? 0 : null,
        title: const Text('我的收藏'),
        actions: [
          Obx(
            () => _showVideoFavMenu.value
                ? IconButton(
                    onPressed: () => Get.toNamed('/createFav')?.then(
                      (data) {
                        if (data != null) {
                          final list =
                              _favController.loadingState.value.dataOrNull;
                          if (list != null && list.isNotEmpty) {
                            list.insert(1, data);
                            _favController.loadingState.refresh();
                          } else {
                            _favController.loadingState.value = Success([data]);
                          }
                        }
                      },
                    ),
                    icon: const Icon(Icons.add),
                    tooltip: '新建收藏夹',
                  )
                : const SizedBox.shrink(),
          ),
          Obx(
            () => _showVideoFavMenu.value
                ? IconButton(
                    onPressed: () {
                      if (_favController.loadingState.value.isSuccess) {
                        if (!_favController.isEnd) {
                          SmartDialog.showToast('加载全部收藏夹再排序');
                          return;
                        }
                        Get.to(
                          FavFolderSortPage(favController: _favController),
                        );
                      }
                    },
                    icon: const Icon(Icons.sort),
                    tooltip: '收藏夹排序',
                  )
                : const SizedBox.shrink(),
          ),
          Obx(
            () => _showVideoFavMenu.value
                ? IconButton(
                    onPressed: () {
                      if (_favController.loadingState.value case Success(
                        :final response,
                      )) {
                        try {
                          final item = response!.first;
                          Get.toNamed(
                            '/favSearch',
                            arguments: {
                              'type': 1,
                              'mediaId': item.id,
                              'title': item.title,
                              'count': item.mediaCount,
                              'isOwner': true,
                            },
                          );
                        } catch (_) {}
                      }
                    },
                    icon: const Icon(Icons.search_outlined),
                    tooltip: '搜索',
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ViewSafeArea(
        child: Column(
          children: [
            if (isApple)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: tokens!.groupedTrackBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: AnimatedBuilder(
                    animation: _tabController.animation ?? _tabController,
                    builder: (context, _) {
                      final curIdx = _tabController.index;
                      return ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: FavTabType.values.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 2),
                        itemBuilder: (context, i) {
                          final selected = i == curIdx;
                          return GestureDetector(
                            onTap: () {
                              if (i == curIdx) {
                                try {
                                  switch (FavTabType.values[i]) {
                                    case FavTabType.video: _favController.scrollController.animToTop();
                                    case FavTabType.article: Get.find<FavArticleController>().scrollController.animToTop();
                                    case FavTabType.topic: Get.find<FavTopicController>().scrollController.animToTop();
                                    case FavTabType.cheese: Get.find<FavCheeseController>().scrollController.animToTop();
                                    default:
                                  }
                                } catch (_) {}
                              } else {
                                _tabController.animateTo(i);
                              }
                            },
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: selected ? tokens.cardBg : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: selected ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 4, offset: const Offset(0, 1))] : null,
                              ),
                              child: Text(
                                FavTabType.values[i].title,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                                  color: selected ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              )
            else
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: FavTabType.values.map((item) => Tab(text: item.title)).toList(),
                onTap: (index) {
                  try {
                    if (!_tabController.indexIsChanging) {
                      switch (FavTabType.values[index]) {
                        case FavTabType.video: _favController.scrollController.animToTop();
                        case FavTabType.article: Get.find<FavArticleController>().scrollController.animToTop();
                        case FavTabType.topic: Get.find<FavTopicController>().scrollController.animToTop();
                        case FavTabType.cheese: Get.find<FavCheeseController>().scrollController.animToTop();
                        default:
                      }
                    }
                  } catch (_) {}
                },
              ),
            Expanded(
              child: tabBarView(
                controller: _tabController,
                children: FavTabType.values.map((item) => item.page).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
