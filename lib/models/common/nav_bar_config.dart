import 'package:PiliPlus/common/widgets/modern_icons.dart';
import 'package:PiliPlus/common/widgets/apple_icons.dart';
import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/models/common/enum_with_label.dart';
import 'package:PiliPlus/pages/dynamics/view.dart';
import 'package:PiliPlus/pages/history/view.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/mine/view.dart';
import 'package:material_ui/material_ui.dart';

enum NavigationBarType implements EnumWithLabel {
  home(
    '首页',
    Icon(Icons.home_outlined),
    Icon(Icons.home),
    Icon(AppleIcons.home),
    Icon(AppleIcons.homeFill),
    Icon(ModernIcons.home),
    Icon(ModernIcons.homeFill),
    HomePage(),
  ),
  dynamics(
    '动态',
    Icon(CustomIcons.motion_photos_on_outlined),
    Icon(CustomIcons.motion_photos_on),
    Icon(AppleIcons.dynamic),
    Icon(AppleIcons.dynamicFill),
    Icon(ModernIcons.dynamic),
    Icon(ModernIcons.dynamicFill),
    DynamicsPage(),
  ),
  history(
    '历史',
    Icon(Icons.watch_later_outlined),
    Icon(Icons.watch_later),
    Icon(AppleIcons.watchLater),
    Icon(AppleIcons.watchLaterFill),
    Icon(ModernIcons.watchLater),
    Icon(ModernIcons.watchLaterFill),
    HistoryPage(isTab: true),
  ),
  mine(
    '我的',
    Icon(Icons.person_outline),
    Icon(Icons.person),
    Icon(AppleIcons.person),
    Icon(AppleIcons.personFill),
    Icon(ModernIcons.person),
    Icon(ModernIcons.personFill),
    MinePage(),
  ),
  ;

  @override
  final String label;
  final Icon icon;
  final Icon selectIcon;
  final Icon appleIcon;
  final Icon appleSelectIcon;
  final Icon modernIcon;
  final Icon modernSelectIcon;
  final Widget page;

  const NavigationBarType(
    this.label,
    this.icon,
    this.selectIcon,
    this.appleIcon,
    this.appleSelectIcon,
    this.modernIcon,
    this.modernSelectIcon,
    this.page,
  );
}