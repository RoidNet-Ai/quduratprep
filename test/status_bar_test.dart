import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quduratprep/core/theme/app_theme.dart';

/// The app bar is transparent over a cream page, so the system bar style has to
/// be stated rather than inferred. This test fails if it stops following the
/// theme, which is how white icons on a cream background get shipped.
void main() {
  test('the status bar icons follow the page brightness', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final style = AppTheme.build(brightness).appBarTheme.systemOverlayStyle;
      expect(style, isNotNull, reason: 'the app bar must state a system bar style');
      final dark = brightness == Brightness.dark;
      expect(style!.statusBarIconBrightness, dark ? Brightness.light : Brightness.dark);
      expect(style.systemNavigationBarIconBrightness, dark ? Brightness.light : Brightness.dark);
      expect(style.statusBarColor, const Color(0x00000000));
    }
  });

  test('the app bar stays transparent over the page colour', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final theme = AppTheme.build(brightness);
      expect(theme.appBarTheme.backgroundColor, const Color(0x00000000));
      // The page behind the bar is what the icons must contrast with.
      expect(theme.scaffoldBackgroundColor, isNot(const Color(0xFFFFFFFF)));
    }
  });
}
