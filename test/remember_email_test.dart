import 'package:cs310_watchlist/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

void main() {
  final fields = find.byType(EditableText);
  final remember = find.widgetWithText(CheckboxListTile, 'Remember email');

  Future<void> launch(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      WatchlistApp(
        auth: DemoAuthService(),
        movies: DemoMovieService(),
        watchlist: MemoryWatchlistRepository(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('remember email saves a successful login and clears on opt-out', (
    tester,
  ) async {
    await launch(tester);
    final prefs = await SharedPreferences.getInstance();
    await tap(tester, find.text('New here? Sign up'));
    expect(tester.widget<CheckboxListTile>(remember).value, isFalse);
    await tester.enterText(fields.first, '  demo@example.com  ');
    await tester.enterText(fields.last, 'test-only');
    await tap(tester, remember);
    expect(prefs.getKeys(), isEmpty);
    await tap(tester, find.text('Create account'));
    expect(prefs.getKeys(), {'rememberEmail'});
    expect(prefs.getString('rememberEmail'), 'demo@example.com');

    await tap(tester, find.byTooltip('Log out'));
    expect(
      tester.widget<EditableText>(fields.first).controller.text,
      'demo@example.com',
    );
    expect(tester.widget<EditableText>(fields.last).controller.text, isEmpty);
    expect(tester.widget<CheckboxListTile>(remember).value, isTrue);
    await tester.enterText(fields.first, 'different@example.com');
    await tester.enterText(fields.last, 'wrong-password');
    await tap(tester, find.text('Log in'));
    expect(find.text('Check your email and password.'), findsOneWidget);
    expect(prefs.getString('rememberEmail'), 'demo@example.com');

    await tap(tester, remember);
    expect(prefs.getKeys(), isEmpty);
    await tester.enterText(fields.first, 'demo@example.com');
    await tester.enterText(fields.last, 'test-only');
    await tap(tester, find.text('Log in'));
    expect(find.byType(NavigationBar), findsOneWidget);
    await tap(tester, find.byTooltip('Log out'));
    expect(tester.widget<EditableText>(fields.first).controller.text, isEmpty);
    expect(tester.widget<CheckboxListTile>(remember).value, isFalse);
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('successful authentication does not opt in automatically', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.text('New here? Sign up'));
    expect(tester.widget<CheckboxListTile>(remember).value, isFalse);
    await tester.enterText(fields.first, 'demo@example.com');
    await tester.enterText(fields.last, 'test-only');
    await tap(tester, find.text('Create account'));
    await tap(tester, find.byTooltip('Log out'));
    expect(tester.widget<EditableText>(fields.first).controller.text, isEmpty);
    expect(tester.widget<CheckboxListTile>(remember).value, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('switching forms clears validation and keeps the typed email', (
    tester,
  ) async {
    await launch(tester);

    await tap(tester, find.text('Log in'));
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    await tap(tester, find.text('New here? Sign up'));
    expect(find.text('Email is required'), findsNothing);
    expect(find.text('Password is required'), findsNothing);

    await tester.enterText(fields.first, 'missing-domain');
    await tester.enterText(fields.last, 'short');
    await tap(tester, find.text('Create account'));

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Use at least 6 characters'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tap(tester, find.text('Already registered? Log in'));
    expect(find.text('Enter a valid email address'), findsNothing);
    expect(find.text('Use at least 6 characters'), findsNothing);
    expect(
      tester.widget<EditableText>(fields.first).controller.text,
      'missing-domain',
    );
    expect(tester.widget<EditableText>(fields.last).controller.text, isEmpty);

    await tap(tester, find.text('Log in'));
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });
}
