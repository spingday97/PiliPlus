import 'package:PiliPlus/common/widgets/apple_icons.dart';
import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/http/login.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/about/view.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/pages/setting/widgets/multi_select_dialog.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/neu_style.dart';
import 'package:PiliPlus/common/widgets/press_scale.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class _SettingsModel {
  final SettingType type;
  final String? subtitle;
  final Icon icon;

  const _SettingsModel({
    required this.type,
    this.subtitle,
    required this.icon,
  });
}

class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  late SettingType _type = .privacySetting;
  final RxBool _noAccount = Accounts.account.isEmpty.obs;
  late bool _isPortrait;
  late ThemeData theme;

  static const List<_SettingsModel> _items = [
    _SettingsModel(
      type: .styleSetting,
      subtitle: '横屏适配（平板）、侧栏、列宽、首页、动态红点、主题、字号、图片、帧率等',
      icon: Icon(Icons.style_outlined),
    ),
    _SettingsModel(
      type: .videoSetting,
      subtitle: '画质、音质、解码、缓冲、音频输出等',
      icon: Icon(Icons.video_settings_outlined),
    ),
    _SettingsModel(
      type: .playSetting,
      subtitle: '双击/长按、全屏、后台播放、弹幕、字幕、底部进度条等',
      icon: Icon(Icons.touch_app_outlined),
    ),
    _SettingsModel(
      type: .dmSetting,
      subtitle: '点击弹幕、弹幕行高、彩色弹幕、合并弹幕',
      icon: Icon(CustomIcons.dm_settings),
    ),
    _SettingsModel(
      type: .recommendSetting,
      subtitle: '推荐来源（web/app）、刷新保留内容、过滤器',
      icon: Icon(Icons.explore_outlined),
    ),
    _SettingsModel(
      type: .replySetting,
      subtitle: '过滤、屏蔽、记录、默认展示等',
      icon: Icon(Icons.comment_outlined),
    ),
    _SettingsModel(
      type: .dynSetting,
      subtitle: '过滤、屏蔽、默认展示等',
      icon: Icon(CustomIcons.motion_photos_on_outlined),
    ),
    _SettingsModel(
      type: .privacySetting,
      subtitle: '账号、黑名单',
      icon: Icon(Icons.privacy_tip_outlined),
    ),
    _SettingsModel(
      type: .extraSetting,
      subtitle: '震动、搜索、收藏、ai、评论、动态、代理、更新检查等',
      icon: Icon(Icons.extension_outlined),
    ),
    _SettingsModel(
      type: .about,
      icon: Icon(Icons.info_outline),
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
    _isPortrait = MediaQuery.isPortraitOf(context);
  }

  @override
  Widget build(BuildContext context) {
    final isApple = Pref.appleStyleUi;
    return SimpleScaffold(
      backgroundColor: isApple ? context.appleTokens.canvasBg : null,
      appBar: AppBar(
        backgroundColor: isApple ? context.appleTokens.canvasBg : null,
        scrolledUnderElevation: isApple ? 0 : null,
        title: _isPortrait ? const Text('设置') : Text(_type.title),
      ),
      body: ViewSafeArea(
        child: _isPortrait
            ? _buildList(theme)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: _buildList(theme),
                  ),
                  VerticalDivider(
                    width: 1,
                    color: theme.colorScheme.outline.withValues(alpha: 0.1),
                  ),
                  Expanded(
                    flex: 6,
                    child: switch (_type) {
                      .about => const AboutPage(showAppBar: false),
                      _ => CommonSetting(settingType: _type, showAppBar: false),
                    },
                  ),
                ],
              ),
      ),
    );
  }

  @override
  void dispose() {
    _noAccount.close();
    super.dispose();
  }

  void _toPage(SettingType type) {
    if (_isPortrait) {
      Get.to(
        () => switch (type) {
          .about => const AboutPage(),
          _ => CommonSetting(settingType: type),
        },
      );
    } else {
      _type = type;
      setState(() {});
    }
  }

  Color? _getTileColor(ThemeData theme, SettingType type) {
    if (_isPortrait) {
      return null;
    } else {
      return type == _type ? theme.colorScheme.onInverseSurface : null;
    }
  }

  Widget _buildList(ThemeData theme) {
    final padding = MediaQuery.viewPaddingOf(context);
    TextStyle titleStyle = theme.textTheme.titleMedium!;
    TextStyle subTitleStyle = theme.textTheme.labelMedium!.copyWith(
      color: theme.colorScheme.outline,
    );
    if (Pref.appleStyleUi || Pref.iosStyleUi || Pref.modernCardUi) {
      return _buildModernList(theme, padding, titleStyle, subTitleStyle);
    }
    return ListView(
      padding: EdgeInsets.only(bottom: padding.bottom + 100),
      children: [
        _buildSearchItem(theme),
        ..._items
            .take(_items.length - 1)
            .map(
              (item) => ListTile(
                tileColor: _getTileColor(theme, item.type),
                onTap: () => _toPage(item.type),
                leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55), shape: BoxShape.circle), child: Center(child: item.icon)),
                title: Text(item.type.title, style: titleStyle),
                subtitle: item.subtitle == null
                    ? null
                    : Text(item.subtitle!, style: subTitleStyle),
              ),
            ),
        ListTile(onTap: () => Get.toNamed('/aiSetting'), leading: const Icon(Icons.auto_awesome_outlined), title: Text('AI 助手与搭子', style: titleStyle), subtitle: Text('OpenAI 兼容 / Gemini、人设与 Token 统计', style: subTitleStyle)),
        ListTile(onTap: () => LoginPageController.switchAccountDialog(context),
          leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55), shape: BoxShape.circle), child: Center(child: const Icon(Icons.switch_account_outlined))),
          title: Text('切换账号', style: titleStyle),
        ),
        Obx(
          () => _noAccount.value
              ? const SizedBox.shrink()
              : ListTile(
                  leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55), shape: BoxShape.circle), child: Center(child: const Icon(Icons.logout_outlined))),
                  onTap: () => _logoutDialog(context),
                  title: Text('退出登录', style: titleStyle),
                ),
        ),
        ListTile(
          tileColor: _getTileColor(theme, _items.last.type),
          onTap: () => _toPage(_items.last.type),
          leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55), shape: BoxShape.circle), child: Center(child: _items.last.icon)),
          title: Text(_items.last.type.title, style: titleStyle),
        ),
      ],
    );
  }

  Future<void> _removeAccounts(Set<LoginAccount> accounts) async {
    await Accounts.deleteAll(accounts);
    if (mounted) _noAccount.value = Accounts.account.isEmpty;
  }

  static Future<LoginAccount?> _logoutWrapper(LoginAccount account) async {
    try {
      final res = await LoginHttp.logout(account);
      return res.isSuccess ? account : null;
    } catch (e, s) {
      Utils.reportError(e, s);
      return null;
    }
  }

  Future<void> _logoutDialog(BuildContext context) async {
    final result = await showDialog<Set<LoginAccount>>(
      context: context,
      builder: (context) => MultiSelectDialog<LoginAccount>(
        title: '选择要登出的账号uid',
        initValues: const Iterable.empty(),
        values: {
          for (final i in Accounts.account.values) i: i.mid.toString(),
        },
      ),
    );
    if (!context.mounted || result == null || result.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('提示'),
          content: Text(
            "确认要退出以下账号登录吗\n\n${result.map((i) => i.mid).join('\n')}",
          ),
          actions: [
            TextButton(
              onPressed: Get.back,
              child: Text(
                '点错了',
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            ),
            TextButton(
              onPressed: () {
                Get.back();
                _removeAccounts(result);
              },
              child: Text(
                '仅登出',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
            TextButton(
              onPressed: () async {
                SmartDialog.showLoading();
                final res = await Future.wait(result.map(_logoutWrapper));
                SmartDialog.dismiss();
                final logoutAccounts = res.nonNulls.toSet();
                if (logoutAccounts.isEmpty) {
                  SmartDialog.showToast('所选账号均退出登录失败');
                } else {
                  Get.back();
                  _removeAccounts(logoutAccounts);
                  if (logoutAccounts.length != result.length) {
                    result.removeWhere(logoutAccounts.contains);
                    SmartDialog.showToast(
                      '账号 ${result.map((i) => i.mid).join(",")} 退出登录失败',
                    );
                  }
                }
              },
              child: const Text('确认'),
            ),
          ],
        );
      },
    );
  }

    Widget _buildModernList(
    ThemeData theme,
    EdgeInsets padding,
    TextStyle titleStyle,
    TextStyle subTitleStyle,
  ) {
    _SettingsModel itemOf(SettingType type) =>
        _items.firstWhere((e) => e.type == type); Color _badgeColor(SettingType type) => switch (type) { SettingType.styleSetting => const Color(0xFFFF2D55), SettingType.videoSetting => const Color(0xFF007AFF), SettingType.playSetting => const Color(0xFFAF52DE), SettingType.dmSetting => const Color(0xFFFF9500), SettingType.recommendSetting => const Color(0xFF34C759), SettingType.replySetting => const Color(0xFF30B0C7), SettingType.dynSetting => const Color(0xFF5856D6), SettingType.privacySetting => const Color(0xFFFF3B30), SettingType.extraSetting => const Color(0xFFFFCC00), SettingType.about => const Color(0xFF8E8E93) , _ => const Color(0xFF8E8E93),};

    Widget buildTile({
      required Widget icon,
      required String title,
      String? subtitle,
      required VoidCallback onTap,
      Color? iconColor,
      bool selected = false,
      String? statusPill,
    }) {
      final color = iconColor ?? theme.colorScheme.primary;
      final isDark = theme.brightness == Brightness.dark;
      final isApple = Pref.appleStyleUi;
      final isModernCard = Pref.modernCardUi && !NeuStyle.enabled && !isApple;
      final tile = ListTile(
        selected: selected,
        tileColor: selected ? theme.colorScheme.onInverseSurface : null,
        onTap: onTap,
        leading: NeuStyle.enabled
            ? Container(width: 36, height: 36, decoration: NeuStyle.raised(isDark: isDark, radius: 18, blur: 6, offset: 2.5), child: Center(child: IconTheme(data: IconThemeData(color: color, size: 19), child: icon)))
            : isModernCard
                ? Container(width: 36, height: 36, decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, color.withValues(alpha: 0.72)])), child: Center(child: IconTheme(data: const IconThemeData(color: Colors.white, size: 19), child: AppleIcons.wrapLeading(icon) ?? icon)))
                : (isApple || Pref.iosStyleUi)
                    ? Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: IconTheme(
                          data: const IconThemeData(color: Colors.white, size: 17),
                          child: AppleIcons.wrapLeading(icon) ?? icon,
                        ),
                      )
                    : icon,
        title: Text(title, style: titleStyle),
        subtitle: subtitle == null ? null : Text(subtitle, style: subTitleStyle),
        trailing: statusPill != null
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                  child: Text(statusPill, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: color)),
                ),
                const SizedBox(width: 4),
                Icon(AppleIcons.resolve(Icons.chevron_right_rounded), size: 20, color: theme.colorScheme.outline.withValues(alpha: 0.55)),
              ])
            : (NeuStyle.enabled || isModernCard || Pref.iosStyleUi || isApple
                ? Icon(AppleIcons.resolve(Icons.chevron_right_rounded), size: 20, color: theme.colorScheme.outline.withValues(alpha: 0.55))
                : null),
      ); final wrapped = NeuStyle.enabled ? Container(margin: const EdgeInsets.only(bottom: 10), decoration: NeuStyle.raised(isDark: isDark, radius: 16), clipBehavior: Clip.antiAlias, child: tile) : tile; return PressScale(scale: 0.985, child: wrapped);
    }

    Widget buildSettingTile(SettingType type, String title) {
      final item = itemOf(type);
      return buildTile(
        icon: item.icon,
        title: title,
                statusPill: type == SettingType.styleSetting ? (Pref.appleStyleUi ? 'Apple 风格' : (Pref.modernCardUi && !NeuStyle.enabled ? '现代轻卡片' : null)) : null,
        subtitle: item.subtitle, iconColor: _badgeColor(item.type),
        selected: !_isPortrait && _type == type,
        onTap: () => _toPage(type),
      );
    }

    final isApple = Pref.appleStyleUi;
    final tokens = isApple ? context.appleTokens : null;

    Widget buildGroup(String title, List<Widget> children) {
      final isDark = theme.brightness == Brightness.dark;
      final isModernCard = Pref.modernCardUi && !NeuStyle.enabled && !isApple;
      final groupedChildren = isApple
          ? [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0 && children[i] is! Obx)
                  Divider(height: 0.5, thickness: 0.5, indent: 58, color: tokens!.hairlineBorder),
                children[i],
              ],
            ]
          : children;
      return Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, isApple ? 16 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(isApple ? 12 : 4, 0, 4, isApple ? 6 : 8),
              child: Text(
                title,
                style: isApple
                    ? TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurfaceVariant)
                    : theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
              ),
            ),
            NeuStyle.enabled
                ? Column(children: children)
                : Container(
                    decoration: isApple
                        ? BoxDecoration(
                            color: tokens!.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: tokens.hairlineBorder, width: 0.5),
                          )
                        : BoxDecoration(
                            color: isModernCard ? (isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white) : (theme.cardTheme.color ?? theme.colorScheme.surface),
                            borderRadius: BorderRadius.circular(isModernCard ? 16 : 14),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04), blurRadius: 10, offset: const Offset(0, 2))],
                          ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: groupedChildren),
                  ),
          ],
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.only(bottom: padding.bottom + 100),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(14, isApple ? 4 : 8, 14, 14),
          child: isApple
              ? Material(
                  color: tokens!.groupedTrackBg,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Get.toNamed('/settingsSearch'),
                    child: SizedBox(
                      height: 36,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(AppleIcons.resolve(Icons.search_rounded), size: 17, color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 5),
                          Text('搜索', style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  ),
                )
              : NeuStyle.enabled
                  ? _buildSearchItem(theme)
                  : Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.12), width: 0.7),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _buildSearchItem(theme),
                    ),
        ),
        buildGroup('外观与交互', [
          buildSettingTile(SettingType.styleSetting, '外观与界面'),
          buildSettingTile(SettingType.dynSetting, '动态与动态流'),
          buildSettingTile(SettingType.recommendSetting, '推荐与首页'),
        ]),
        buildGroup('播放与体验', [
          buildSettingTile(SettingType.videoSetting, '音视频解码'),
          buildSettingTile(SettingType.playSetting, '播放控制'),
          buildSettingTile(SettingType.dmSetting, '弹幕设置'),
          buildSettingTile(SettingType.replySetting, '评论设置'),
        ]),
        buildGroup('账号与安全', [
          buildSettingTile(SettingType.privacySetting, '隐私与账号'),
          buildTile(
            icon: const Icon(Icons.switch_account_outlined),
            title: '切换账号',
            onTap: () => LoginPageController.switchAccountDialog(context),
          ),
          Obx(
            () => _noAccount.value
                ? const SizedBox.shrink()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isApple)
                        Divider(height: 0.5, thickness: 0.5, indent: 58, color: tokens!.hairlineBorder),
                      buildTile(
                        icon: const Icon(Icons.logout_outlined),
                        iconColor: theme.colorScheme.error,
                        title: '退出登录',
                        onTap: () => _logoutDialog(context),
                      ),
                    ],
                  ),
          ),
        ]),
        buildGroup('系统与关于', [
          buildTile(icon: const Icon(Icons.auto_awesome_outlined), iconColor: isApple ? const Color(0xFF5856D6) : const Color(0xFF00B894), title: 'AI 助手与搭子', subtitle: 'OpenAI 兼容 / Gemini、人设与 Token 统计', onTap: () => Get.toNamed('/aiSetting')),
          buildSettingTile(SettingType.extraSetting, '更多设置'),
          buildSettingTile(SettingType.about, '关于与检查更新'),
        ]),
      ],
    );
  }

  Widget _buildSearchItem(ThemeData theme) => Padding(
    padding: const EdgeInsets.only(
      left: 16,
      right: 16,
      bottom: 8,
    ),
    child:Container(decoration: NeuStyle.enabled ? NeuStyle.inset(isDark: theme.brightness == Brightness.dark, radius: 14) : BoxDecoration(color: theme.colorScheme.onInverseSurface, borderRadius: const BorderRadius.all(Radius.circular(50))), clipBehavior: Clip.antiAlias, child: Material(
 type: MaterialType.transparency,
      child: InkWell(
        onTap: () => Get.toNamed('/settingsSearch'),
        borderRadius: const BorderRadius.all(Radius.circular(50)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  size: 18,
                  applyTextScaling: true,
                  AppleIcons.resolve(Icons.search),
                ),
                Text(
                  ' 搜索',
                  style: TextStyle(height: 1),
                  strutStyle: StrutStyle(height: 1, leading: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    ),),
  );
}
