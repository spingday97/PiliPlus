import 'package:PiliPlus/common/design/apple_tokens.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/font_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder, CupertinoThemeData;
import 'package:flutter/foundation.dart' show PlatformDispatcher;
import 'package:material_ui/material_ui.dart';

abstract final class ThemeUtils {
  static late ThemeData lightTheme;

  static late ThemeData darkTheme;

  static late ThemeMode themeMode;

  static ThemeData get theme {
    if (themeMode == .dark ||
        (themeMode == .system &&
            PlatformDispatcher.instance.platformBrightness == .dark)) {
      return darkTheme;
    }
    return lightTheme;
  }

  static bool get isDarkMode => theme.isDark;

  static String themeUrl(bool isDark) =>
      'native.theme=${isDark ? 2 : 1}&night=${isDark ? 1 : 0}';

  static ThemeData getThemeData({
    required ColorScheme colorScheme,
    required bool isDynamic,
    bool isDark = false,
  }) {
    final fontWeight = Pref.appFontWeight;
    final fontFamily = FontUtils.fontFamily;

    TextTheme? textTheme;
    if (fontWeight != .normal) {
      final textStyle = TextStyle(fontWeight: fontWeight);
      textTheme = TextTheme(
        displayLarge: textStyle,
        displayMedium: textStyle,
        displaySmall: textStyle,
        headlineLarge: textStyle,
        headlineMedium: textStyle,
        headlineSmall: textStyle,
        titleLarge: textStyle,
        titleMedium: textStyle,
        titleSmall: textStyle,
        bodyLarge: textStyle,
        bodyMedium: textStyle,
        bodySmall: textStyle,
        labelLarge: textStyle,
        labelMedium: textStyle,
        labelSmall: textStyle,
      );
    }

    final isApple = Pref.appleStyleUi;
    final tokens = AppleDesignTokens.resolve(isDark: isDark, accent: colorScheme.primary);
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: isApple ? tokens.canvasBg : null,
      splashFactory: isApple ? NoSplash.splashFactory : null,
      highlightColor: isApple ? tokens.hairlineBorder.withValues(alpha: 0.10) : null,
      dividerTheme: isApple
          ? DividerThemeData(
              color: tokens.hairlineBorder,
              thickness: 0.5,
              space: 0.5,
            )
          : null,
      extensions: <ThemeExtension<dynamic>>[tokens],
      fontFamily: fontFamily,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        titleSpacing: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        surfaceTintColor: isApple ? Colors.transparent : null,
        backgroundColor: isApple ? tokens.canvasBg : colorScheme.surface,
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: fontWeight,
          fontFamily: fontFamily,
          color: colorScheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        surfaceTintColor: isDark ? colorScheme.surfaceContainerHighest : null,
      ),
      floatingActionButtonTheme: isApple
          ? FloatingActionButtonThemeData(
              backgroundColor: tokens.accent,
              foregroundColor: Colors.white,
              elevation: 2,
              highlightElevation: 3,
              shape: const StadiumBorder(),
            )
          : null,
      tabBarTheme: isApple
          ? TabBarThemeData(
              dividerColor: Colors.transparent,
              dividerHeight: 0,
              labelColor: tokens.accent,
              unselectedLabelColor: colorScheme.onSurfaceVariant,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: tokens.elevatedBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: tokens.hairlineBorder, width: 0.5),
              ),
            )
          : null,
      snackBarTheme: isApple
          ? SnackBarThemeData(
              elevation: 4,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: tokens.hairlineBorder, width: 0.5),
              ),
              actionTextColor: tokens.accent,
              closeIconColor: colorScheme.onSurfaceVariant,
              backgroundColor: tokens.elevatedBg,
              contentTextStyle: TextStyle(
                fontFamily: fontFamily,
                fontWeight: fontWeight,
                color: colorScheme.onSurface,
              ),
            )
          : SnackBarThemeData(
              elevation: 20,
              actionTextColor: colorScheme.primary,
              closeIconColor: colorScheme.secondary,
              backgroundColor: colorScheme.secondaryContainer,
              contentTextStyle: TextStyle(
                fontFamily: fontFamily,
                fontWeight: fontWeight,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
      popupMenuTheme: isApple
          ? PopupMenuThemeData(
              elevation: 6,
              color: tokens.elevatedBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: tokens.hairlineBorder, width: 0.5),
              ),
            )
          : PopupMenuThemeData(
              surfaceTintColor: isDark ? colorScheme.surfaceContainerHighest : null,
            ),
      cardTheme: isApple
          ? CardThemeData(
              elevation: 0,
              margin: EdgeInsets.zero,
              color: tokens.cardBg,
              shadowColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.cardRadius),
                side: BorderSide(color: tokens.hairlineBorder, width: 0.6),
              ),
            )
          : CardThemeData(
              elevation: 1,
              margin: EdgeInsets.zero,
              shadowColor: Colors.transparent,
              surfaceTintColor: isDark ? colorScheme.onSurfaceVariant : null,
            ),
      progressIndicatorTheme: isDark
          ? ProgressIndicatorThemeData(
              // ignore: deprecated_member_use
              year2023: false,
              refreshBackgroundColor: colorScheme.onInverseSurface,
            )
          // ignore: deprecated_member_use
          : const ProgressIndicatorThemeData(year2023: false),
      dialogTheme: DialogThemeData(
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: isApple ? FontWeight.w600 : fontWeight,
          fontFamily: fontFamily,
          color: colorScheme.onSurface,
        ),
        backgroundColor: isApple ? tokens.elevatedBg : colorScheme.surface,
        surfaceTintColor: isApple ? Colors.transparent : null,
        shape: isApple
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: tokens.hairlineBorder, width: 0.5),
              )
            : null,
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 420),
      ),
      bottomSheetTheme: isApple
          ? BottomSheetThemeData(
              backgroundColor: tokens.elevatedBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(tokens.sheetRadius)),
              ),
            )
          : BottomSheetThemeData(
              backgroundColor: colorScheme.surface,
              shape: const RoundedRectangleBorder(
                borderRadius: Style.bottomSheetRadius,
              ),
            ),
      // ignore: deprecated_member_use
      sliderTheme: const SliderThemeData(year2023: false),
      tooltipTheme: TooltipThemeData(
        textStyle: TextStyle(
          fontSize: 14,
          color: Colors.white,
          fontFamily: fontFamily,
          fontWeight: fontWeight,
        ),
        decoration: const BoxDecoration(
          color: Color(0xE6616161), // Colors.grey[700]!.withValues(alpha: 0.9)
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        selectionHandleColor: colorScheme.primary,
      ),
      switchTheme: isApple
          ? SwitchThemeData(
              padding: .zero,
              materialTapTargetSize: .shrinkWrap,
              thumbColor: const WidgetStatePropertyAll(Colors.white),
              trackColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const Color(0xFF34C759);
                }
                return tokens.groupedTrackBg;
              }),
              trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            )
          : const SwitchThemeData(
              padding: .zero,
              materialTapTargetSize: .shrinkWrap,
              thumbIcon: WidgetStateProperty<Icon?>.fromMap(
                <WidgetStatesConstraint, Icon?>{
                  WidgetState.selected: Icon(Icons.done),
                  WidgetState.any: null,
                },
              ),
            ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
      ),
      listTileTheme: const ListTileThemeData(controlAffinity: .leading),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(
          shadowColor: WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: isApple ? const CupertinoPageTransitionsBuilder() : const ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: const CupertinoPageTransitionsBuilder(),
        },
      ),
    );
    if (isDark && Pref.isPureBlackTheme) {
      return darkenTheme(theme);
    }
    return theme;
  }

  static ThemeData darkenTheme(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final color = colorScheme.surfaceContainerHighest.darken(0.7);
    return theme.copyWith(
      extensions: <ThemeExtension<dynamic>>[AppleDesignTokens.resolve(isDark: true, isPureBlack: true, accent: colorScheme.primary)],
      canvasColor: Colors.black,
      scaffoldBackgroundColor: Colors.black,
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: Colors.black,
      ),
      cardTheme: theme.cardTheme.copyWith(
        color: colorScheme.surfaceContainer.darken(0.75),
      ),
      dialogTheme: theme.dialogTheme.copyWith(backgroundColor: color),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        backgroundColor: color,
      ),
      bottomNavigationBarTheme: theme.bottomNavigationBarTheme.copyWith(
        backgroundColor: color,
      ),
      navigationBarTheme: theme.navigationBarTheme.copyWith(
        backgroundColor: color,
      ),
      navigationRailTheme: theme.navigationRailTheme.copyWith(
        backgroundColor: Colors.black,
      ),
      popupMenuTheme: theme.popupMenuTheme.copyWith(color: color),
      colorScheme: colorScheme.copyWith(
        primary: colorScheme.primary.darken(0.1),
        onPrimary: colorScheme.onPrimary.darken(0.1),
        primaryContainer: colorScheme.primaryContainer.darken(0.1),
        onPrimaryContainer: colorScheme.onPrimaryContainer.darken(0.1),
        inversePrimary: colorScheme.inversePrimary.darken(0.1),
        secondary: colorScheme.secondary.darken(0.05),
        onSecondary: colorScheme.onSecondary.darken(0.05),
        secondaryContainer: colorScheme.secondaryContainer.darken(0.05),
        onSecondaryContainer: colorScheme.onSecondaryContainer.darken(0.05),
        error: colorScheme.error.darken(0.05),
        surface: Colors.black,
        onSurface: colorScheme.onSurface.darken(0.15),
        surfaceTint: colorScheme.surfaceTint.darken(),
        inverseSurface: colorScheme.inverseSurface.darken(),
        onInverseSurface: colorScheme.onInverseSurface.darken(),
        surfaceContainer: colorScheme.surfaceContainer.darken(),
        surfaceContainerHigh: colorScheme.surfaceContainerHigh.darken(),
        surfaceContainerHighest: colorScheme.surfaceContainerHighest.darken(
          0.4,
        ),
      ),
    );
  }
}
