import 'package:cs310_watchlist/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

void main() {
  testWidgets('Cancel leaves the deck alone and Apply filters by Sci-Fi', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final auth = DemoAuthService();
    await auth.signUp('demo@example.com', 'test-only');
    await tester.pumpWidget(
      WatchlistApp(
        auth: auth,
        movies: DemoMovieService(),
        watchlist: MemoryWatchlistRepository(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> selectSciFi() async {
      await tap(find.widgetWithText(OutlinedButton, 'Filters'));
      await tap(find.byType(DropdownButton<String>));
      await tester.scrollUntilVisible(
        find.text('Sci-Fi'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(find.text('Sci-Fi').last);
    }

    await selectSciFi();
    await tap(find.text('Cancel'));
    expect(find.text('All genres  ·  Any year  ·  Any score'), findsOneWidget);
    await tap(find.widgetWithText(OutlinedButton, 'Skip'));
    expect(find.text('Parasite'), findsOneWidget);

    await selectSciFi();
    await tap(find.text('Apply'));
    expect(find.text('Sci-Fi  ·  Any year  ·  Any score'), findsOneWidget);
    expect(find.text('Interstellar'), findsOneWidget);
    await tap(find.widgetWithText(OutlinedButton, 'Skip'));
    expect(find.text('No more matching movies'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
