import 'package:PiliPlus/common/widgets/apple_icons.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;

enum StatType {
  view(Icons.remove_red_eye_outlined, AppleIcons.eye, '观看'),
  danmaku(Icons.subtitles_outlined, AppleIcons.danmaku, '弹幕'),
  like(Icons.thumb_up_outlined, AppleIcons.like, '点赞'),
  reply(Icons.comment_outlined, AppleIcons.comment, '评论'),
  follow(Icons.favorite_border, AppleIcons.heart, '关注'),
  play(Icons.play_circle_outlined, AppleIcons.play, '播放'),
  listen(Icons.headset_outlined, AppleIcons.headphones, '播放'),
  ;

  final IconData iconData;
  final IconData appleIconData;
  final String label;
  const StatType(this.iconData, this.appleIconData, this.label);
}
