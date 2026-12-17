import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/common/search/search_type.dart';
import 'package:PiliPlus/models/search/result.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:PiliPlus/services/ai_companion/ai_context_builder.dart';
import 'package:PiliPlus/services/ai_companion/pet_memory_store.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

class AiIntentDispatcher {
  static Future<String?> dispatch(AiStructuredReply structured) async {
    final action = structured.action.trim().toLowerCase();
    final keyword = structured.keyword;
    final roomIdStr = structured.roomId;
    final bvid = structured.bvid;
    final midStr = structured.mid;

    switch (action) {
      case 'search_video':
        if (keyword.isEmpty) return null;
        Get.toNamed(
          '/searchResult',
          parameters: {'keyword': keyword},
          arguments: const {'fromSearch': false, 'initIndex': 0},
        );
        return '已搜索视频：$keyword';

      case 'search_live':
        if (keyword.isEmpty) return null;
        final liveIdx = SearchType.actives.indexOf(SearchType.live_room);
        Get.toNamed(
          '/searchResult',
          parameters: {'keyword': keyword},
          arguments: {
            'fromSearch': false,
            'initIndex': liveIdx >= 0 ? liveIdx : 3,
          },
        );
        return '已搜索直播：$keyword';

      case 'open_live':
        final directId = int.tryParse(roomIdStr);
        if (directId != null && directId > 0) {
          PageUtils.toLiveRoom(directId);
          return '已打开直播间：$directId';
        }
        if (keyword.isNotEmpty) {
          final res = await SearchHttp.searchByType<SearchLiveData>(
            searchType: SearchType.live_room,
            keyword: keyword,
            page: 1,
            onSuccess: (_) {},
          );
          if (res case Success(:final response)) {
            final list = response.list;
            if (list != null && list.isNotEmpty && list.first.roomid != null) {
              final rid = list.first.roomid!;
              PageUtils.toLiveRoom(rid);
              return '已匹配并打开直播间：${list.first.uname ?? rid}';
            }
          }
          SmartDialog.showToast('未找到正在开播的「$keyword」直播间');
        }
        return null;

      case 'open_video':
        if (bvid.isNotEmpty) {
          final cid = await SearchHttp.ab2c(bvid: bvid);
          if (cid != null) {
            PageUtils.toVideoPage(bvid: bvid, cid: cid);
            return '已打开视频：$bvid';
          }
        }
        if (keyword.isNotEmpty) {
          final res = await SearchHttp.searchByType<SearchVideoData>(
            searchType: SearchType.video,
            keyword: keyword,
            page: 1,
            onSuccess: (_) {},
          );
          if (res case Success(:final response)) {
            final list = response.list;
            if (list != null && list.isNotEmpty) {
              final first = list.first;
              final cid = await SearchHttp.ab2c(
                aid: first.aid,
                bvid: first.bvid,
              );
              if (cid != null) {
                PageUtils.toVideoPage(
                  aid: first.aid,
                  bvid: first.bvid,
                  cid: cid,
                  cover: first.cover,
                  title: first.title,
                );
                return '已打开视频：${first.title}';
              }
            }
          }
          SmartDialog.showToast('未找到匹配视频：$keyword');
        }
        return null;

      case 'open_user':
        final directMid = int.tryParse(midStr);
        if (directMid != null && directMid > 0) {
          Get.toNamed('/member?mid=$directMid');
          return '已打开 UP 主主页：$directMid';
        }
        if (keyword.isNotEmpty) {
          final res = await SearchHttp.searchByType<SearchUserData>(
            searchType: SearchType.bili_user,
            keyword: keyword,
            page: 1,
            onSuccess: (_) {},
          );
          if (res case Success(:final response)) {
            final list = response.list;
            if (list != null && list.isNotEmpty) {
              final first = list.first;
              final uid = first.mid;
              if (uid != null && uid > 0) {
                Get.toNamed('/member?mid=$uid');
                return '已打开 UP 主主页：${first.uname ?? uid}';
              }
            }
          }
          SmartDialog.showToast('未找到 UP 主：$keyword');
        }
        return null;

      case 'open_route':
        final route = (structured.params['route'] ?? structured.keyword).trim();
        if (route.isEmpty) return null;
        final mapped = switch (route) {
          'setting' || 'settings' || '设置' => '/setting',
          'aiSetting' || 'ai_setting' || 'AI设置' => '/aiSetting',
          'settingsSearch' || '设置搜索' => '/settingsSearch',
          'danmakuBlock' || '弹幕屏蔽' => '/danmakuBlock',
          'liveDmBlockPage' || '直播弹幕屏蔽' => '/liveDmBlockPage',
          'playSpeedSet' || '倍速设置' => '/playSpeedSet',
          'fav' || '收藏' => '/fav',
          'later' || '稍后再看' => '/later',
          'history' || '历史记录' => '/history',
          'dynamics' || '动态' => '/dynamics',
          'hot' || '热门' => '/hot',
          'whisper' || '私信' || '消息' => '/whisper',
          'replyMe' || '回复' => '/replyMe',
          _ => route.startsWith('/') ? route : '/$route',
        };
        Get.toNamed(mapped);
        return '已为你打开对应页面';

      case 'go_back':
        Get.back();
        return '已返回上一页';

      case 'check_live_follow':
        try {
          final res = await LiveHttp.liveFollow(1);
          if (res case Success(:final response)) {
            final list = response.list ?? const [];
            if (list.isEmpty) return '当前关注的 UP 主都没有开播哦';
            final names = list.take(6).map((e) => '${e.uname}(${e.title})').join('；');
            return '正在开播：$names';
          }
        } catch (_) {}
        return '获取关注开播列表失败';

      case 'go_home':
        Get.until((route) => route.isFirst);
        return '已返回首页';

      case 'seek_to':
        final secRaw = (structured.params['seconds'] ?? structured.params['sec'] ?? '').trim();
        final sec = double.tryParse(secRaw);
        if (sec == null || sec < 0) return null;
        final pc = PlPlayerController.instance;
        if (pc == null) return '当前没有正在播放的视频';
        await pc.seekTo(Duration(seconds: sec.round()));
        return '已跳转到 ${sec.round()} 秒';

      case 'set_speed':
        final speedRaw = (structured.params['speed'] ?? '').trim();
        final speed = double.tryParse(speedRaw);
        if (speed == null || speed <= 0) return null;
        final pc = PlPlayerController.instance;
        if (pc == null) return '当前没有正在播放的视频';
        final clamped = speed.clamp(0.25, 5.0).toDouble();
        await pc.setPlaybackSpeed(clamped);
        return '已将倍速调整为 ${clamped}x';

      case 'toggle_danmaku':
        final pc = PlPlayerController.instance;
        if (pc == null) return '当前没有正在播放的视频';
        final enabledRaw = (structured.params['enabled'] ?? '').trim().toLowerCase();
        if (enabledRaw == 'true' || enabledRaw == '1' || enabledRaw == 'on') {
          pc.enableShowDanmakuAdaptive.value = true;
        } else if (enabledRaw == 'false' || enabledRaw == '0' || enabledRaw == 'off') {
          pc.enableShowDanmakuAdaptive.value = false;
        } else {
          pc.enableShowDanmakuAdaptive.toggle();
        }
        return pc.enableShowDanmakuAdaptive.value ? '已开启弹幕' : '已关闭弹幕';

      case 'toggle_audio_only':
        final pc = PlPlayerController.instance;
        if (pc == null) return '当前没有正在播放的视频';
        pc.onlyPlayAudio.toggle();
        return pc.onlyPlayAudio.value ? '已切换为仅听音频' : '已恢复视频画面';

      case 'triple':
        final page = AiPageContextTracker.current.value;
        if (page?.onTripleAction == null) return '当前页面不支持一键三连';
        await page!.onTripleAction!.call();
        return '已为你执行一键三连';

      case 'save_memory':
        final fact = (structured.params['fact'] ?? structured.keyword).trim();
        if (fact.isEmpty) return null;
        await PetMemoryStore.addFact(fact);
        return '已记住：$fact';

      case 'none':
      default:
        return null;
    }
  }
}
