import 'package:cs310_watchlist/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

void main() {
  testWidgets('Credits scrolls and closes at 320 × 568 with 200% text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final auth = DemoAuthService();
    await auth.signUp('credits@example.com', 'test-only');
    await tester.pumpWidget(
      WatchlistApp(
        auth: auth,
        movies: DemoMovieService(),
        watchlist: MemoryWatchlistRepository(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Credits'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    final scrollable = find.descendant(
      of: dialog,
      matching: find.byType(Scrollable),
    );
    final scrollPosition = tester.state<ScrollableState>(scrollable).position;
    expect(scrollPosition.maxScrollExtent, greaterThan(0));
    await tester.drag(scrollable, const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(scrollPosition.pixels, greaterThan(0));

    final close = find.widgetWithText(TextButton, 'Close');
    expect(close.hitTestable(), findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(dialog, findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
