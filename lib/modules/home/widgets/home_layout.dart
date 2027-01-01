import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';

class HomeLayout {
  static const double pageHPadding = 16;
  static const double pageVPadding = 10;
  static const double maxContentWidth = 1280;

  static const double sectionGap = 24;
  static const double innerGap = 12;

  static const double gridSpacing = 12;

  static double horizontalPadding(double width) {
    if (width >= AppBreakpoints.large) return 28;
    if (width >= AppBreakpoints.compact) return 22;
    return pageHPadding;
  }
}
