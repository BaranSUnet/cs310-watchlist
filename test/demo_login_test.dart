import 'package:cs310_watchlist/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

void main() {
  const demoEmail = String.fromEnvironment('WATCHLIST_DEMO_EMAIL');
  const demoPassword = String.fromEnvironment('WATCHLIST_DEMO_PASSWORD');
  final configured = demoEmail.isNotEmpty && demoPassword.isNotEmpty;
  final shortcut = find.text('Use demo account');
  final signUpLink = find.text('New here? Sign up');
  final loginButton = find.text('Log in');
  final fields = find.byType(EditableText);
  final remember = find.widgetWithText(CheckboxListTile, 'Remember email');

  Future<void> launch(WidgetTester tester, DemoAuthService auth) async {
    await tester.pumpWidget(
      WatchlistApp(
        auth: auth,
        movies: DemoMovieService(),
        watchlist: MemoryWatchlistRepository(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    expect(finder.hitTestable(), findsOneWidget);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('shortcut is offered only on login with both settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await launch(tester, DemoAuthService());

    expect(shortcut, configured ? findsOneWidget : findsNothing);
    await tap(tester, signUpLink);
    expect(shortcut, findsNothing);
  });

  for (final initiallyRemembered in [true, false]) {
    testWidgets('demo login preserves Remember email ($initiallyRemembered)', (
      tester,
    ) async {
      final previousEmail = initiallyRemembered ? 'previous@example.com' : null;
      SharedPreferences.setMockInitialValues({'rememberEmail': ?previousEmail});
      final auth = DemoAuthService();
      await auth.signUp(demoEmail, demoPassword);
      await auth.logout();
      await launch(tester, auth);
      final prefs = await SharedPreferences.getInstance();

      expect(
        tester.widget<EditableText>(fields.first).controller.text,
        previousEmail ?? '',
      );
      final originalPreference = tester.widget<CheckboxListTile>(remember);
      expect(originalPreference.value, initiallyRemembered);
      expect(originalPreference.onChanged, isNotNull);
      await tap(tester, find.byTooltip('Show password'));
      await tap(tester, shortcut);

      expect(
        tester.widget<EditableText>(fields.first).controller.text == demoEmail,
        isTrue,
      );
      final password = tester.widget<EditableText>(fields.last);
      expect(password.controller.text == demoPassword, isTrue);
      expect(password.obscureText, isTrue);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.widget<CheckboxListTile>(remember).onChanged, isNull);
      await tap(tester, remember);
      expect(
        tester.widget<CheckboxListTile>(remember).value,
        initiallyRemembered,
      );
      expect(prefs.getString('rememberEmail'), previousEmail);

      await tap(tester, loginButton);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tap(tester, find.byTooltip('Log out'));

      expect(prefs.getKeys(), {if (initiallyRemembered) 'rememberEmail'});
      expect(prefs.getString('rememberEmail'), previousEmail);
      expect(
        tester.widget<EditableText>(fields.first).controller.text,
        previousEmail ?? '',
      );
      expect(tester.widget<EditableText>(fields.last).controller.text, isEmpty);
      expect(
        tester.widget<CheckboxListTile>(remember).value,
        initiallyRemembered,
      );
      expect(tester.widget<CheckboxListTile>(remember).onChanged, isNotNull);
    }, skip: !configured);
  }

  testWidgets('editing the demo email clears and remasks the password', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await launch(tester, DemoAuthService());

    await tap(tester, shortcut);
    await tap(tester, loginButton);
    expect(find.text('Check your email and password.'), findsOneWidget);
    await tap(tester, find.byTooltip('Show password'));
    await tester.ensureVisible(fields.first);
    await tester.enterText(fields.first, 'different@example.com');
    await tester.pumpAndSettle();

    final password = tester.widget<EditableText>(fields.last);
    expect(password.controller.text, isEmpty);
    expect(password.obscureText, isTrue);
    expect(tester.widget<CheckboxListTile>(remember).onChanged, isNotNull);
    await tap(tester, loginButton);
    expect(find.text('Password is required'), findsOneWidget);
  }, skip: !configured);

  testWidgets('switching to sign-up clears both autofilled values', (
    tester,
  ) async {
    const previousEmail = 'previous@example.com';
    SharedPreferences.setMockInitialValues({'rememberEmail': previousEmail});
    await launch(tester, DemoAuthService());

    await tap(tester, shortcut);
    await tap(tester, signUpLink);

    expect(shortcut, findsNothing);
    expect(tester.widget<EditableText>(fields.first).controller.text, isEmpty);
    expect(tester.widget<EditableText>(fields.last).controller.text, isEmpty);
    final preference = tester.widget<CheckboxListTile>(remember);
    expect(preference.value, isTrue);
    expect(preference.onChanged, isNotNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('rememberEmail'), previousEmail);
  }, skip: !configured);
}
