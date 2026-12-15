import 'package:cs310_watchlist/screens/access_screen.dart';
import 'package:cs310_watchlist/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_services.dart';

void main() {
  final password = find.byType(EditableText).last;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('login and sign-up each start with a hidden password', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: watchlistTheme,
        home: AccessScreen(auth: DemoAuthService()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    await tester.enterText(password, 'login-test');
    await tap(tester, find.byTooltip('Show password'));
    expect(tester.widget<EditableText>(password).obscureText, isFalse);
    expect(tester.widget<EditableText>(password).controller.text, 'login-test');
    await tap(tester, find.byTooltip('Hide password'));
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    expect(tester.widget<EditableText>(password).controller.text, 'login-test');

    await tap(tester, find.byTooltip('Show password'));
    await tap(tester, find.text('New here? Sign up'));
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    expect(tester.widget<EditableText>(password).controller.text, isEmpty);
    await tester.enterText(password, 'signup-test');
    await tap(tester, find.byTooltip('Show password'));
    expect(tester.widget<EditableText>(password).obscureText, isFalse);
    expect(
      tester.widget<EditableText>(password).controller.text,
      'signup-test',
    );
    await tap(tester, find.text('Already registered? Log in'));
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    expect(tester.widget<EditableText>(password).controller.text, isEmpty);
  });
}
