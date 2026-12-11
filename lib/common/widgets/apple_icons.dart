// ignore_for_file: constant_identifier_names

import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/common/widgets/modern_icons.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart' show Icon, IconData, Widget;
import 'package:font_awesome_flutter/font_awesome_flutter.dart' show FontAwesomeIcons;
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart' show MdiIcons;

abstract final class AppleIcons {
  static const _kFontFam = 'apple_icons';

  static const IconData play = IconData(0xe900, fontFamily: _kFontFam);
  static const IconData playFill = IconData(0xe901, fontFamily: _kFontFam);
  static const IconData danmaku = IconData(0xe902, fontFamily: _kFontFam);
  static const IconData danmakuFill = IconData(0xe903, fontFamily: _kFontFam);
  static const IconData like = IconData(0xe904, fontFamily: _kFontFam);
  static const IconData likeFill = IconData(0xe905, fontFamily: _kFontFam);
  static const IconData coin = IconData(0xe906, fontFamily: _kFontFam);
  static const IconData coinFill = IconData(0xe907, fontFamily: _kFontFam);
  static const IconData star = IconData(0xe908, fontFamily: _kFontFam);
  static const IconData starFill = IconData(0xe909, fontFamily: _kFontFam);
  static const IconData comment = IconData(0xe90a, fontFamily: _kFontFam);
  static const IconData commentFill = IconData(0xe90b, fontFamily: _kFontFam);
  static const IconData share = IconData(0xe90c, fontFamily: _kFontFam);
  static const IconData watchLater = IconData(0xe90d, fontFamily: _kFontFam);
  static const IconData watchLaterFill = IconData(0xe90e, fontFamily: _kFontFam);
  static const IconData download = IconData(0xe90f, fontFamily: _kFontFam);
  static const IconData downloadFill = IconData(0xe910, fontFamily: _kFontFam);
  static const IconData dislike = IconData(0xe911, fontFamily: _kFontFam);
  static const IconData dislikeFill = IconData(0xe912, fontFamily: _kFontFam);
  static const IconData more = IconData(0xe913, fontFamily: _kFontFam);
  static const IconData eye = IconData(0xe914, fontFamily: _kFontFam);
  static const IconData heart = IconData(0xe915, fontFamily: _kFontFam);
  static const IconData headphones = IconData(0xe916, fontFamily: _kFontFam);
  static const IconData dmOff = IconData(0xe917, fontFamily: _kFontFam);
  static const IconData home = IconData(0xe918, fontFamily: _kFontFam);
  static const IconData homeFill = IconData(0xe919, fontFamily: _kFontFam);
  static const IconData dynamic = IconData(0xe91a, fontFamily: _kFontFam);
  static const IconData dynamicFill = IconData(0xe91b, fontFamily: _kFontFam);
  static const IconData person = IconData(0xe91c, fontFamily: _kFontFam);
  static const IconData personFill = IconData(0xe91d, fontFamily: _kFontFam);
  static const IconData search = IconData(0xe91e, fontFamily: _kFontFam);
  static const IconData bell = IconData(0xe91f, fontFamily: _kFontFam);
  static const IconData refresh = IconData(0xe920, fontFamily: _kFontFam);
  static const IconData ellipsis = IconData(0xe921, fontFamily: _kFontFam);
  static const IconData settings = IconData(0xe922, fontFamily: _kFontFam);
  static const IconData subscriptions = IconData(0xe923, fontFamily: _kFontFam);
  static const IconData history = IconData(0xe924, fontFamily: _kFontFam);
  static const IconData dmSettings = IconData(0xe925, fontFamily: _kFontFam);

  static final Map<IconData, IconData> _appleMap = <IconData, IconData>{
    // CustomIcons
    CustomIcons.dm_on: danmaku,
    CustomIcons.dm_off: dmOff,
    CustomIcons.dm_settings: dmSettings,
    CustomIcons.download: download,
    CustomIcons.flip_rotate_90: CupertinoIcons.arrow_up_down,
    CustomIcons.motion_photos_on_outlined: CupertinoIcons.play_circle,
    CustomIcons.player_dm_tip_back: CupertinoIcons.arrow_uturn_left,
    CustomIcons.player_dm_tip_copy: CupertinoIcons.doc_on_doc,
    CustomIcons.player_dm_tip_like: like,
    CustomIcons.player_dm_tip_like_solid: likeFill,
    CustomIcons.player_dm_tip_recall: CupertinoIcons.trash,
    CustomIcons.replay_rounded: refresh,
    CustomIcons.shield_play_arrow: CupertinoIcons.shield_lefthalf_fill,
    CustomIcons.touch_app_rotate_270: CupertinoIcons.hand_draw,
    CustomIcons.view_headline_rotate_90: CupertinoIcons.chart_bar,

    // FontAwesomeIcons
    FontAwesomeIcons.arrowLeft: CupertinoIcons.chevron_back,
    FontAwesomeIcons.b: coin,
    FontAwesomeIcons.house: home,
    FontAwesomeIcons.lock: CupertinoIcons.lock_fill,
    FontAwesomeIcons.lockOpen: CupertinoIcons.lock_open_fill,
    FontAwesomeIcons.shareFromSquare: share,
    FontAwesomeIcons.solidStar: starFill,
    FontAwesomeIcons.solidThumbsUp: likeFill,
    FontAwesomeIcons.star: star,
    FontAwesomeIcons.thumbsUp: like,

    // Player & video controls
    Icons.album_outlined: CupertinoIcons.music_albums,
    Icons.audiotrack_rounded: CupertinoIcons.music_note,
    Icons.auto_awesome_outlined: CupertinoIcons.sparkles,
    Icons.av_timer: CupertinoIcons.speedometer,
    Icons.av_timer_outlined: CupertinoIcons.speedometer,
    Icons.brightness_high: CupertinoIcons.sun_max_fill,
    Icons.brightness_low: CupertinoIcons.sun_min,
    Icons.brightness_medium: CupertinoIcons.sun_min_fill,
    Icons.cast: CupertinoIcons.tv,
    Icons.chevron_right_rounded: CupertinoIcons.chevron_right,
    Icons.closed_caption_off_outlined: CupertinoIcons.captions_bubble,
    Icons.closed_caption_off_rounded: CupertinoIcons.captions_bubble_fill,
    Icons.closed_caption_outlined: CupertinoIcons.captions_bubble,
    Icons.comment_outlined: comment,
    Icons.done: CupertinoIcons.checkmark,
    Icons.download_outlined: download,
    Icons.error_outline: CupertinoIcons.exclamationmark_circle,
    Icons.fast_forward_rounded: CupertinoIcons.goforward,
    Icons.fast_rewind_rounded: CupertinoIcons.gobackward,
    Icons.file_open_outlined: CupertinoIcons.doc_text,
    Icons.flip: CupertinoIcons.arrow_left_right,
    Icons.fullscreen: CupertinoIcons.arrow_up_left_arrow_down_right,
    Icons.fullscreen_exit: CupertinoIcons.arrow_down_right_arrow_up_left,
    Icons.fullscreen_exit_outlined: CupertinoIcons.arrow_down_right_arrow_up_left,
    Icons.fullscreen_outlined: CupertinoIcons.arrow_up_left_arrow_down_right,
    Icons.gps_fixed_outlined: CupertinoIcons.scope,
    Icons.headphones: headphones,
    Icons.headphones_outlined: headphones,
    Icons.hourglass_top_outlined: CupertinoIcons.hourglass,
    Icons.image_outlined: CupertinoIcons.photo,
    Icons.info_outline: CupertinoIcons.info_circle,
    Icons.keyboard_arrow_up_rounded: CupertinoIcons.chevron_up,
    Icons.link: CupertinoIcons.link,
    Icons.list: CupertinoIcons.list_bullet,
    Icons.more_horiz_rounded: ellipsis,
    Icons.more_vert: ellipsis,
    Icons.more_vert_outlined: ellipsis,
    Icons.note_alt_outlined: CupertinoIcons.doc_plaintext,
    Icons.pause_circle_outline: CupertinoIcons.pause_circle,
    Icons.photo_camera: CupertinoIcons.camera_fill,
    Icons.photo_camera_outlined: CupertinoIcons.camera,
    Icons.picture_in_picture_outlined: CupertinoIcons.rectangle_on_rectangle,
    Icons.play_arrow_rounded: CupertinoIcons.play_fill,
    Icons.play_circle_outline: play,
    Icons.play_circle_outlined: play,
    Icons.playlist_play: CupertinoIcons.music_note_list,
    Icons.push_pin: CupertinoIcons.pin_fill,
    Icons.push_pin_outlined: CupertinoIcons.pin,
    Icons.refresh: refresh,
    Icons.refresh_outlined: refresh,
    Icons.repeat: CupertinoIcons.repeat,
    Icons.rotate_left: CupertinoIcons.rotate_left,
    Icons.rotate_right: CupertinoIcons.rotate_right,
    Icons.show_chart: CupertinoIcons.graph_square,
    Icons.skip_next: CupertinoIcons.forward_end_fill,
    Icons.skip_previous: CupertinoIcons.backward_end_fill,
    Icons.stay_current_landscape_outlined: CupertinoIcons.tv,
    Icons.subtitles_outlined: CupertinoIcons.captions_bubble,
    Icons.translate: CupertinoIcons.globe,
    Icons.volume_down: CupertinoIcons.speaker_1_fill,
    Icons.volume_off: CupertinoIcons.speaker_slash_fill,
    Icons.volume_up: CupertinoIcons.speaker_2_fill,
    Icons.volume_up_outlined: CupertinoIcons.speaker_2,
    Icons.watch_later_outlined: watchLater,

    // Setting home & submenus (style, video, play, extra, privacy, recommend)
    Icons.airplane_ticket_outlined: CupertinoIcons.ticket,
    Icons.animation: CupertinoIcons.sparkles,
    Icons.apps_outlined: CupertinoIcons.square_grid_2x2,
    Icons.autofps_select_outlined: CupertinoIcons.gauge,
    Icons.battery_3_bar: CupertinoIcons.battery_75_percent,
    Icons.beach_access_outlined: CupertinoIcons.umbrella,
    Icons.block: CupertinoIcons.nosign,
    Icons.bolt_outlined: CupertinoIcons.bolt,
    Icons.bookmark_add_outlined: CupertinoIcons.bookmark,
    Icons.border_bottom_outlined: CupertinoIcons.rectangle_dock,
    Icons.brightness_6_outlined: CupertinoIcons.sun_max,
    Icons.calendar_view_week_outlined: CupertinoIcons.rectangle_split_3x1,
    Icons.casino_outlined: CupertinoIcons.shuffle,
    Icons.chrome_reader_mode_outlined: CupertinoIcons.book,
    Icons.color_lens_outlined: CupertinoIcons.paintbrush,
    Icons.color_lens_rounded: CupertinoIcons.paintbrush_fill,
    Icons.dark_mode_outlined: CupertinoIcons.moon,
    Icons.data_thresholding_outlined: CupertinoIcons.chart_bar_square,
    Icons.delete_outlined: CupertinoIcons.trash,
    Icons.design_services_outlined: CupertinoIcons.pencil_outline,
    Icons.donut_large_rounded: CupertinoIcons.circle_grid_hex,
    Icons.download_for_offline_outlined: download,
    Icons.emoji_emotions_outlined: CupertinoIcons.smiley,
    Icons.engineering_outlined: CupertinoIcons.wrench,
    Icons.exit_to_app: CupertinoIcons.square_arrow_right,
    Icons.exit_to_app_outlined: CupertinoIcons.square_arrow_right,
    Icons.expand_more: CupertinoIcons.chevron_down,
    Icons.expand_outlined: CupertinoIcons.arrow_up_down,
    Icons.explore_outlined: CupertinoIcons.compass,
    Icons.extension_outlined: CupertinoIcons.cube_box,
    Icons.favorite_border_outlined: heart,
    Icons.fit_screen_outlined: CupertinoIcons.viewfinder,
    Icons.flash_on_outlined: CupertinoIcons.bolt_fill,
    Icons.flashlight_on_outlined: CupertinoIcons.lightbulb,
    Icons.format_color_fill_outlined: CupertinoIcons.drop,
    Icons.format_list_numbered_rtl_sharp: CupertinoIcons.list_number,
    Icons.hd_outlined: CupertinoIcons.tv,
    Icons.history: history,
    Icons.home_outlined: home,
    Icons.invert_colors: CupertinoIcons.circle_lefthalf_fill,
    Icons.layers_outlined: CupertinoIcons.layers,
    Icons.live_tv: CupertinoIcons.tv,
    Icons.local_fire_department_outlined: CupertinoIcons.flame,
    Icons.local_parking: CupertinoIcons.pause_circle,
    Icons.lock_outline: CupertinoIcons.lock,
    Icons.lock_outline_rounded: CupertinoIcons.lock,
    Icons.logout_outlined: CupertinoIcons.square_arrow_right,
    Icons.memory_outlined: CupertinoIcons.desktopcomputer,
    Icons.menu: CupertinoIcons.line_horizontal_3,
    Icons.motion_photos_auto_outlined: CupertinoIcons.play_circle,
    Icons.motion_photos_on_outlined: CupertinoIcons.play_circle,
    Icons.motion_photos_pause_outlined: CupertinoIcons.pause_circle,
    Icons.movie_creation_outlined: CupertinoIcons.film,
    Icons.multitrack_audio: CupertinoIcons.waveform,
    Icons.music_video_outlined: CupertinoIcons.music_albums,
    Icons.opacity_outlined: CupertinoIcons.drop,
    Icons.open_in_browser: CupertinoIcons.globe,
    Icons.open_in_full: CupertinoIcons.arrow_up_left_arrow_down_right,
    Icons.open_with_outlined: CupertinoIcons.move,
    Icons.palette_outlined: CupertinoIcons.paintbrush,
    Icons.people_alt_outlined: CupertinoIcons.person_2,
    Icons.people_outlined: CupertinoIcons.person_2,
    Icons.perm_data_setting_outlined: CupertinoIcons.slider_horizontal_3,
    Icons.person_outline: person,
    Icons.person_outlined: person,
    Icons.photo_outlined: CupertinoIcons.photo,
    Icons.pinch: CupertinoIcons.zoom_in,
    Icons.preview_outlined: eye,
    Icons.privacy_tip_outlined: CupertinoIcons.hand_raised,
    Icons.search: search,
    Icons.search_outlined: search,
    Icons.search_rounded: search,
    Icons.shop_outlined: CupertinoIcons.bag,
    Icons.speaker_outlined: CupertinoIcons.speaker_2,
    Icons.speed: CupertinoIcons.speedometer,
    Icons.speed_outlined: CupertinoIcons.speedometer,
    Icons.storage: CupertinoIcons.tray_2,
    Icons.storage_outlined: CupertinoIcons.tray_2,
    Icons.style_outlined: CupertinoIcons.paintbrush,
    Icons.swap_horiz_outlined: CupertinoIcons.arrow_right_arrow_left,
    Icons.swap_vert: CupertinoIcons.arrow_up_arrow_down,
    Icons.switch_account_outlined: CupertinoIcons.person_2,
    Icons.system_update_alt: CupertinoIcons.arrow_down_circle,
    Icons.tab: CupertinoIcons.rectangle_stack,
    Icons.text_fields: CupertinoIcons.textformat,
    Icons.timer_outlined: CupertinoIcons.timer,
    Icons.tips_and_updates_outlined: CupertinoIcons.lightbulb,
    Icons.toc_outlined: CupertinoIcons.list_bullet_indent,
    Icons.touch_app_outlined: CupertinoIcons.hand_point_left,
    Icons.vertical_align_bottom_outlined: CupertinoIcons.arrow_down_to_line,
    Icons.vertical_align_top_outlined: CupertinoIcons.arrow_up_to_line,
    Icons.vibration_outlined: CupertinoIcons.device_phone_portrait,
    Icons.video_settings_outlined: CupertinoIcons.slider_horizontal_3,
    Icons.view_array_outlined: CupertinoIcons.rectangle_split_3x1,
    Icons.visibility_off_outlined: CupertinoIcons.eye_slash,
    Icons.warning_amber_rounded: CupertinoIcons.exclamationmark_triangle,
    Icons.web_asset: CupertinoIcons.macwindow,
    Icons.whatshot_outlined: CupertinoIcons.flame,
    Icons.window: CupertinoIcons.macwindow,
    Icons.zoom_in_outlined: CupertinoIcons.zoom_in,

    // MdiIcons
    MdiIcons.accountOutline: person,
    MdiIcons.advertisements: CupertinoIcons.exclamationmark_bubble,
    MdiIcons.angleAcute: CupertinoIcons.compass,
    MdiIcons.arrowExpandVertical: CupertinoIcons.arrow_up_down,
    MdiIcons.bellBadgeOutline: bell,
    MdiIcons.bellCogOutline: bell,
    MdiIcons.chartTimelineVariantShimmer: CupertinoIcons.waveform_path,
    MdiIcons.cloudPlusOutline: CupertinoIcons.cloud_download,
    MdiIcons.debugStepOver: CupertinoIcons.arrow_uturn_right,
    MdiIcons.dotsHorizontalCircleOutline: more,
    MdiIcons.dragVariant: CupertinoIcons.line_horizontal_3,
    MdiIcons.folderDownloadOutline: download,
    MdiIcons.medalOutline: CupertinoIcons.rosette,
    MdiIcons.motionPlayOutline: play,
    MdiIcons.musicNotePlus: CupertinoIcons.music_note,
    MdiIcons.panVertical: CupertinoIcons.arrow_up_arrow_down,
    MdiIcons.sort: CupertinoIcons.sort_down,
    MdiIcons.soundbar: CupertinoIcons.waveform,
    MdiIcons.stickerCircleOutline: CupertinoIcons.smiley,
    MdiIcons.tuneVerticalVariant: CupertinoIcons.slider_horizontal_3,
    MdiIcons.unfoldMoreHorizontal: CupertinoIcons.chevron_up_chevron_down,
    Icons.close: CupertinoIcons.xmark,
    Icons.my_location: CupertinoIcons.scope,
    Icons.notifications_active_outlined: bell,
    Icons.notifications_off_outlined: CupertinoIcons.bell_slash,
    Icons.vertical_align_bottom: CupertinoIcons.arrow_down_to_line,
    Icons.vertical_align_top: CupertinoIcons.arrow_up_to_line,
    MdiIcons.sortAscending: CupertinoIcons.sort_up,
    MdiIcons.sortDescending: CupertinoIcons.sort_down,
    MdiIcons.sortNumericAscending: CupertinoIcons.arrow_up_arrow_down,
    MdiIcons.sortNumericDescending: CupertinoIcons.arrow_up_arrow_down_circle,
  };

  /// Maps Material / Mdi / FontAwesome / Custom icons to Apple SF / Cupertino equivalents
  /// strictly when Apple-style UI is active; returns [icon] unchanged otherwise.
  static IconData resolve(IconData icon) {
    if (Pref.appleStyleUi) return _appleMap[icon] ?? icon;
    if (Pref.modernCardUi) return ModernIcons.resolve(icon);
    return icon;
  }

  /// Replaces an [Icon] widget's [IconData] with its Apple-style equivalent when
  /// [Pref.appleStyleUi] is enabled; leaves non-Icon widgets and non-Apple themes untouched.
  static Widget? wrapLeading(Widget? leading) {
    if ((!Pref.appleStyleUi && !Pref.modernCardUi) || leading == null) return leading;
    if (leading is Icon && leading.icon != null) {
      final mapped = resolve(leading.icon!);
      if (mapped == leading.icon) return leading;
      return Icon(
        mapped,
        key: leading.key,
        size: leading.size,
        fill: leading.fill,
        weight: leading.weight,
        grade: leading.grade,
        opticalSize: leading.opticalSize,
        color: leading.color,
        shadows: leading.shadows,
        semanticLabel: leading.semanticLabel,
        textDirection: leading.textDirection,
        applyTextScaling: leading.applyTextScaling,
        blendMode: leading.blendMode,
      );
    }
    return leading;
  }
}
