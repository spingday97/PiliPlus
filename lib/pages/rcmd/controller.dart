import 'dart:collection' show LinkedHashSet;

import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/rcmd_source.dart';
import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/pages/common/common_controller.dart' show RefreshImplMixin;
import 'package:PiliPlus/pages/common/common_list_controller.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

class RcmdController
    extends
        CommonListController<
          List<BaseRcmdVideoItemModel>,
          BaseRcmdVideoItemModel
        > with RefreshImplMixin {
  static const String _seenCacheKey = 'rcmd_seen_keys_v1';
  static const int _maxPersistedSeen = 400;

  late bool enableSaveLastData;
  late RcmdSource rcmdSource;
  int? lastRefreshAt;
  late bool savedRcmdTip;
  int? _appTopIdx;
  int? _appBottomIdx;
  bool _isRefreshReq = true;
  bool _hasLoadedOnce = false;
  int _emptyRetryCount = 0;
  final LinkedHashSet<String> _persistedSeen = LinkedHashSet<String>();

  @override
  bool get endIfNullOrEmpty => false;

  void resetCursors() {
    _appTopIdx = null;
    _appBottomIdx = null;
    _hasLoadedOnce = false;
    _emptyRetryCount = 0;
  }

  void _loadPersistedSeen() {
    final saved = GStorage.localCache.get(_seenCacheKey);
    if (saved is List) {
      for (final e in saved) {
        if (e is String && e.isNotEmpty) _persistedSeen.add(e);
      }
    }
  }

  void _recordSeen(Iterable<BaseRcmdVideoItemModel> items) {
    for (final item in items) {
      final k = _itemKey(item);
      _persistedSeen.remove(k);
      _persistedSeen.add(k);
    }
    while (_persistedSeen.length > _maxPersistedSeen) {
      _persistedSeen.remove(_persistedSeen.first);
    }
    GStorage.localCache.put(_seenCacheKey, _persistedSeen.toList(growable: false));
  }

  @override
  void onInit() {
    super.onInit();
    rcmdSource = Pref.rcmdSource;
    page = 0;
    enableSaveLastData = Pref.enableSaveLastData;
    savedRcmdTip = Pref.savedRcmdTip;
    _loadPersistedSeen();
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

  List<BaseRcmdVideoItemModel> _filterSeenAndDisperse(
    List<BaseRcmdVideoItemModel> items,
  ) {
    if (items.length <= 2) return items;
    final unseen = <BaseRcmdVideoItemModel>[];
    final seenBefore = <BaseRcmdVideoItemModel>[];
    for (final item in items) {
      if (_persistedSeen.contains(_itemKey(item))) {
        seenBefore.add(item);
      } else {
        unseen.add(item);
      }
    }
    final chosen = unseen.length >= 4 ? unseen : [...unseen, ...seenBefore];
    final dispersed = <BaseRcmdVideoItemModel>[];
    final deferred = <BaseRcmdVideoItemModel>[];
    int? lastMid;
    for (final item in chosen) {
      final mid = item.owner.mid;
      if (mid != null && mid > 0 && mid == lastMid) {
        deferred.add(item);
      } else {
        dispersed.add(item);
        lastMid = mid;
      }
    }
    dispersed.addAll(deferred);
    return dispersed;
  }

  void _updateAppIdx(List<BaseRcmdVideoItemModel> items, bool isRefresh) {
    if ((rcmdSource != RcmdSource.app && rcmdSource != RcmdSource.hybrid) ||
        items.isEmpty) {
      return;
    }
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

  Future<LoadingState<List<BaseRcmdVideoItemModel>>> _safeFetch(
    Future<LoadingState<List<BaseRcmdVideoItemModel>>> Function() fn,
  ) async {
    try {
      return await fn();
    } catch (e) {
      return Error(e.toString());
    }
  }

  Future<LoadingState<List<BaseRcmdVideoItemModel>>> _fetchHybrid() async {
    final results = await Future.wait<LoadingState<List<BaseRcmdVideoItemModel>>>([
      _safeFetch(
        () => VideoHttp.rcmdVideoListApp(
          freshIdx: page,
          idx: _isRefreshReq ? (_appTopIdx ?? 0) : (_appBottomIdx ?? page),
          isRefresh: _isRefreshReq,
          isColdStart: !_hasLoadedOnce,
        ),
      ),
      _safeFetch(
        () => VideoHttp.rcmdVideoList(
          freshIdx: page,
          ps: 14,
          isRefresh: _isRefreshReq && _hasLoadedOnce,
        ),
      ),
    ]);
    final appRes = results[0];
    final webRes = results[1];
    final appList = appRes is Success<List<BaseRcmdVideoItemModel>> ? appRes.response : const <BaseRcmdVideoItemModel>[];
    final webList = webRes is Success<List<BaseRcmdVideoItemModel>> ? webRes.response : const <BaseRcmdVideoItemModel>[];
    if (appRes is! Success && webRes is! Success) {
      return appRes;
    }
    final merged = <BaseRcmdVideoItemModel>[];
    final seen = <String>{};
    final maxLen = appList.length > webList.length ? appList.length : webList.length;
    for (int i = 0; i < maxLen; i++) {
      if (i < appList.length && seen.add(_itemKey(appList[i]))) {
        merged.add(appList[i]);
      }
      if (i < webList.length && seen.add(_itemKey(webList[i]))) {
        merged.add(webList[i]);
      }
    }
    return Success(merged);
  }

  @override
  Future<LoadingState<List<BaseRcmdVideoItemModel>>> customGetData() {
    return switch (rcmdSource) {
      RcmdSource.app => VideoHttp.rcmdVideoListApp(
        freshIdx: page,
        idx: _isRefreshReq ? (_appTopIdx ?? 0) : (_appBottomIdx ?? page),
        isRefresh: _isRefreshReq,
        isColdStart: !_hasLoadedOnce,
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
      RcmdSource.hybrid => _fetchHybrid(),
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
    if (isRefresh) {
      final seen = <String>{};
      final deduped = _filterSeenAndDisperse(_dedup(raw, seen: seen));
      final freshCount = deduped.length;
      _recordSeen(deduped);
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
      if (freshCount < 6 && _emptyRetryCount < 1) {
        _emptyRetryCount++;
        Future.microtask(() {
          if (!isClosed) queryData(false);
        });
      } else {
        _emptyRetryCount = 0;
      }
      return true;
    } else if (loadingState.value case Success(:final response)) {
      final existing = response ?? <BaseRcmdVideoItemModel>[];
      final seen = existing.map(_itemKey).toSet();
      final appended = _filterSeenAndDisperse(_dedup(raw, seen: seen));
      if (appended.isNotEmpty) {
        _recordSeen(appended);
        existing.addAll(appended);
        loadingState.refresh();
      }
      if (appended.length < 6 && _emptyRetryCount < 1) {
        _emptyRetryCount++;
        Future.microtask(() {
          if (!isClosed) queryData(false);
        });
      } else {
        _emptyRetryCount = 0;
      }
      return true;
    }
    _emptyRetryCount = 0;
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
