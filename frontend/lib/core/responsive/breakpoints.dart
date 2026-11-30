import 'package:flutter/material.dart';

/// Padrões de Responsividade e Breakpoints do Sistema SEMOB-SCS
class Breakpoints {
  static const double mobileMax = 767.0;
  static const double tabletMin = 768.0;
  static const double desktopMin = 1200.0;
  static const double wideDesktopMin = 1600.0;
  static const double tvMin = 2200.0;

  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < tabletMin;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= tabletMin && width < desktopMin;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= desktopMin;

  static double largeScreenTextScale(double width) {
    if (width >= tvMin) return 1.8;
    if (width >= wideDesktopMin) return 1.4;
    if (width >= desktopMin) return 1.2;
    return 1;
  }

  static Widget withLargeScreenTextScale(BuildContext context, Widget child) {
    final mediaQuery = MediaQuery.of(context);
    final displayScale = largeScreenTextScale(mediaQuery.size.width);
    if (displayScale == 1) return child;

    final userScale = mediaQuery.textScaler.scale(1);
    return MediaQuery(
      data: mediaQuery.copyWith(
        textScaler: TextScaler.linear(userScale * displayScale),
      ),
      child: child,
    );
  }

  static int getKpiColumns(BuildContext context) {
    return getKpiColumnsForWidth(MediaQuery.sizeOf(context).width);
  }

  static int getKpiColumnsForWidth(double width) {
    if (width < 600) return 1;
    if (width < 768) return 2;
    return 3;
  }
}
