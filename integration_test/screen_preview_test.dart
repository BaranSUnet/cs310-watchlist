import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/services/watchlist_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../test/support/demo_services.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the real SQLite watchlist survives reopen and is per account', (
    tester,
  ) async {
    final dbName =
        'step3_integration_${DateTime.now().microsecondsSinceEpoch}.db';
    final dbPath = path.join(await getDatabasesPath(), dbName);
    final auth = DemoAuthService();
    final movieService = DemoMovieService();
    var repository = SqliteWatchlistRepository(databaseName: dbName);

    Future<void> launch() async {
      await tester.pumpWidget(
        WatchlistApp(auth: auth, movies: movieService, watchlist: repository),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> fill(String address) async {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), address);
      await tester.enterText(fields.at(1), 'test-only');
    }

    Finder tab(String title) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(title),
    );

    try {
      await launch();
      await tap(find.text('New here? Sign up'));
      await fill('first@test.invalid');
      await tap(find.text('Create account'));
      await tap(find.text('Save'));
      await tap(tab('Watchlist'));
      expect(find.text('1 saved'), findsOneWidget);
      await tap(find.text('Watched'));
      await tap(find.byTooltip('Rate Interstellar 4 out of 5'));
      expect(find.text('Your rating: 4/5'), findsOneWidget);

      await tap(find.text('Remove'));
      expect(find.text('Your watchlist is empty'), findsOneWidget);
      expect(await repository.load('first@test.invalid'), isEmpty);
      await tap(find.text('Undo'));
      expect(find.text('1 saved'), findsOneWidget);
      expect(find.text('Your rating: 4/5'), findsOneWidget);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );

      // Reopening the real file also checks that a duplicate cannot reset it.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      final original = await openDatabase(dbPath);
      await original.close();
      repository = SqliteWatchlistRepository(databaseName: dbName);
      await repository.add('first@test.invalid', SavedMovie(demoMovies[0]));
      await launch();
      await tap(tab('Watchlist'));
      expect(find.text('1 saved'), findsOneWidget);
      expect(find.text('Your rating: 4/5'), findsOneWidget);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );

      await tap(find.byTooltip('Log out'));
      expect(find.text('Log in'), findsOneWidget);
      expect(
        Navigator.of(tester.element(find.text('Log in'))).canPop(),
        isFalse,
      );
      await tap(find.text('New here? Sign up'));
      await fill('second@test.invalid');
      await tap(find.text('Create account'));
      await tap(tab('Watchlist'));
      expect(find.text('Your watchlist is empty'), findsOneWidget);
      await tap(find.byTooltip('Log out'));
      await fill('first@test.invalid');
      await tap(find.text('Log in'));
      await tap(tab('Watchlist'));
      await tap(find.text('Remove'));
      expect(find.text('Your watchlist is empty'), findsOneWidget);
      expect(await repository.load('first@test.invalid'), isEmpty);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await deleteDatabase(dbPath);
    }
  });
}
