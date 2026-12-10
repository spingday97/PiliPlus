import 'package:PiliPlus/pages/fav/note/child_view.dart';
import 'package:PiliPlus/pages/fav/note/controller.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:get/get.dart';
import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';

class FavNotePage extends StatefulWidget {
  const FavNotePage({super.key});

  @override
  State<FavNotePage> createState() => _FavNotePageState();
}

class _FavNotePageState extends State<FavNotePage>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
    );
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (Pref.appleStyleUi)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: AnimatedBuilder(
              animation: _tabController.animation ?? _tabController,
              builder: (context, _) {
                final tokens = context.appleTokens;
                final cur = _tabController.index;
                const items = ['未发布笔记', '公开笔记'];
                return Container(
                  height: 32,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    color: tokens.groupedTrackBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      for (int i = 0; i < items.length; i++)
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _tabController.animateTo(i),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: i == cur ? tokens.cardBg : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: i == cur ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 3, offset: const Offset(0, 1))] : null,
                              ),
                              child: Text(
                                items[i],
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: i == cur ? FontWeight.w600 : FontWeight.w500,
                                  color: i == cur ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          )
        else
          Row(
          children: [
            Expanded(
              child: TabBar(
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                splashFactory: NoSplash.splashFactory,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                controller: _tabController,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                dividerHeight: 0,
                indicatorWeight: 0,
                indicatorPadding: const EdgeInsets.symmetric(
                  horizontal: 3,
                  vertical: 8,
                ),
                indicator: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: const BorderRadius.all(Radius.circular(20)),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelStyle:
                    TabBarTheme.of(
                      context,
                    ).labelStyle?.copyWith(fontSize: 14) ??
                    const TextStyle(fontSize: 14),
                labelColor: theme.colorScheme.onSecondaryContainer,
                unselectedLabelColor: theme.colorScheme.outline,
                tabs: const [
                  Tab(text: '未发布笔记'),
                  Tab(text: '公开笔记'),
                ],
                onTap: (index) {
                  try {
                    if (!_tabController.indexIsChanging) {
                      Get.find<FavNoteController>(
                        tag: index == 0 ? 'false' : 'true',
                      ).scrollController.animToTop();
                    }
                  } catch (_) {}
                },
              ),
            ),
            // TextButton(
            //   style: TextButton.styleFrom(
            //     foregroundColor: theme.colorScheme.onSurfaceVariant,
            //     visualDensity: VisualDensity.compact,
            //     tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            //   ),
            //   onPressed: () async {
            //     final favNoteController = Get.find<FavNoteController>(
            //         tag: _tabController.index == 0 ? 'false' : 'true');
            //     if (favNoteController.enableMultiSelect.value) {
            //       favNoteController.onDisable();
            //     } else {
            //       if (favNoteController.loadingState.value.isSuccess &&
            //           favNoteController.loadingState.value.data?.isNotEmpty ==
            //               true) {
            //         favNoteController.enableMultiSelect.value = true;
            //       }
            //     }
            //   },
            //   child: const Text('管理'),
            // ),
            // const SizedBox(width: 12),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            physics: const NeverScrollableScrollPhysics(),
            children: const [
              FavNoteChildPage(isPublish: false),
              FavNoteChildPage(isPublish: true),
            ],
          ),
        ),
      ],
    );
  }
}
