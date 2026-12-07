import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/rcmd_source.dart';
import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/pages/common/common_list_controller.dart';
import 'package:PiliPlus/pages/common/common_controller.dart' show RefreshImplMixin;
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

class RcmdController
    extends
        CommonListController<
          List<BaseRcmdVideoItemModel>,
          BaseRcmdVideoItemModel
        > with RefreshImplMixin {
  late bool enableSaveLastData;
  late RcmdSource rcmdSource;
  int? lastRefreshAt;
  late bool savedRcmdTip;
  int? _appTopIdx;
  int? _appBottomIdx;
  bool _isRefreshReq = true;
  bool _hasLoadedOnce = false;
  int _emptyRetryCount = 0;

  @override
  bool get endIfNullOrEmpty => false;

  @override
  void onInit() {
    super.onInit();
    rcmdSource = Pref.rcmdSource;
    page = 0;
    enableSaveLastData = Pref.enableSaveLastData;
    savedRcmdTip = Pref.savedRcmdTip;
    queryData();
  }

  String _itemKey(BaseRcmdVideoItemModel item) {
    if (item.aid != null && item.aid! > 0) return 'a_${item.aid}';
    if (item.bvid != null && item.bvid!.isNotEmpty) return 'b_${item.bvid}';
    return 't_${item.title}_${item.owner.mid}';
  }

  List<BaseRcmdVideoItemModel> _dedup(
    List<BaseRcmdVideoItemModel> items, {
    Set<String>? seen,
  }) {
    final keys = seen ?? <String>{};
    final out = <BaseRcmdVideoItemModel>[];
    for (final item in items) {
      if (keys.add(_itemKey(item))) {
        out.add(item);
      }
    }
    return out;
  }

  void _updateAppIdx(List<BaseRcmdVideoItemModel> items, bool isRefresh) {
    if (rcmdSource != RcmdSource.app || items.isEmpty) return;
    int? firstIdx;
    int? lastIdx;
    for (final item in items) {
      if (item is RcmdVideoItemAppModel && item.idx != null && item.idx! > 0) {
        firstIdx ??= item.idx;
        lastIdx = item.idx;
      }
    }
    if (isRefresh) {
      if (firstIdx != null) _appTopIdx = firstIdx;
      if (_appBottomIdx == null && lastIdx != null) _appBottomIdx = lastIdx;
    } else {
      if (lastIdx != null) _appBottomIdx = lastIdx;
      if (_appTopIdx == null && firstIdx != null) _appTopIdx = firstIdx;
    }
  }

  @override
  Future<LoadingState<List<BaseRcmdVideoItemModel>>> customGetData() {
    return switch (rcmdSource) {
      RcmdSource.app => VideoHttp.rcmdVideoListApp(
        freshIdx: page,
        idx: _isRefreshReq ? (_appTopIdx ?? 0) : (_appBottomIdx ?? page),
        isRefresh: _isRefreshReq,
      ),
      RcmdSource.web => VideoHttp.rcmdVideoList(
        freshIdx: page,
        ps: 20,
        isRefresh: _isRefreshReq && _hasLoadedOnce,
      ),
      RcmdSource.desktop => VideoHttp.rcmdVideoList(
        freshIdx: page,
        ps: 30,
        desktop: true,
        isRefresh: _isRefreshReq && _hasLoadedOnce,
      ),
    };
  }

  @override
  Future<void> queryData([bool isRefresh = true]) async {
    _isRefreshReq = isRefresh;
    await super.queryData(isRefresh);
    if (loadingState.value case Success(:final response) when response != null && response.isNotEmpty) {
      _hasLoadedOnce = true;
    }
  }

  @override
  bool customHandleResponse(
    bool isRefresh,
    Success<List<BaseRcmdVideoItemModel>> response,
  ) {
    final raw = response.response;
    _updateAppIdx(raw, isRefresh);
    if (raw.isEmpty) {
      if (_emptyRetryCount < 2) {
        _emptyRetryCount++;
        Future.microtask(() {
          if (!isClosed) queryData(isRefresh);
        });
        return true;
      }
      _emptyRetryCount = 0;
      return false;
    }
    _emptyRetryCount = 0;
    if (isRefresh) {
      final seen = <String>{};
      final deduped = _dedup(raw, seen: seen);
      if (enableSaveLastData && loadingState.value.isSuccess) {
        final currentList = loadingState.value.data;
        if (currentList != null && currentList.isNotEmpty) {
          final kept = <BaseRcmdVideoItemModel>[];
          for (final old in currentList) {
            if (seen.add(_itemKey(old))) {
              kept.add(old);
            }
          }
          if (savedRcmdTip) {
            lastRefreshAt = deduped.length;
          }
          if (kept.length > 200) {
            deduped.addAll(kept.take(50));
          } else {
            deduped.addAll(kept);
          }
        }
      }
      loadingState.value = Success(deduped);
      return true;
    } else if (loadingState.value case Success(:final response)) {
      final existing = response ?? <BaseRcmdVideoItemModel>[];
      final seen = existing.map(_itemKey).toSet();
      final appended = _dedup(raw, seen: seen);
      if (appended.isNotEmpty) {
        existing.addAll(appended);
        loadingState.refresh();
      }
      return true;
    }
    return false;
  }

  @override
  Future<void> onRefresh() {
    page = 0;
    isEnd = false;
    _emptyRetryCount = 0;
    return queryData();
  }

  @override
  bool handleError(String? errMsg) {
    final hasData =
        loadingState.value.isSuccess && (loadingState.value.data?.isNotEmpty ?? false);
    if (enableSaveLastData && hasData) {
      SmartDialog.showToast(errMsg ?? '刷新失败，已保留当前推荐');
      return true;
    }
    return false;
  }
  void toTopAndRefresh() {
    scrollController.jumpToTop();
    showRefresh();
  }
}
