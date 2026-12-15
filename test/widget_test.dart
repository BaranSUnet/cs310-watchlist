import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/state/watchlist_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> fillAccess(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'demo@example.com');
    await tester.enterText(fields.at(1), 'movie123');
  }

  Finder tab(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  for (final size in [const Size(320, 568), const Size(430, 932)]) {
    testWidgets('core flows work at ${size.width} × ${size.height}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        WatchlistApp(
          auth: DemoAuthService(),
          movies: DemoMovieService(),
          watchlist: MemoryWatchlistRepository(),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Log in'));
      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);

      await tap(tester, find.text('New here? Sign up'));
      expect(find.text('Create an account'), findsOneWidget);
      await fillAccess(tester);
      await tap(tester, find.text('Create account'));
      expect(find.byType(NavigationBar), findsOneWidget);
      await tap(tester, find.byTooltip('Log out'));
      await fillAccess(tester);
      await tester.enterText(find.byType(TextFormField).at(1), 'incorrect');
      await tap(tester, find.text('Log in'));
      expect(find.text('Check your email and password.'), findsOneWidget);
      await fillAccess(tester);
      await tap(tester, find.text('Log in'));

      await tap(tester, find.text('Filters'));
      await tester.enterText(find.byType(TextFormField).last, 'abc');
      await tap(tester, find.text('Apply'));
      expect(find.text('Enter a year from 1888 to 2100'), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      expect(find.text('Interstellar'), findsOneWidget);
      await tap(tester, find.text('Filters'));
      await tester.enterText(find.byType(TextFormField).last, '2019');
      await tap(tester, find.text('Apply'));
      expect(find.text('Parasite'), findsOneWidget);

      final card = find.byType(Dismissible);
      await tester.ensureVisible(card);
      await tester.drag(card, const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.text('No more matching movies'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tap(tester, tab('Watchlist'));
      expect(find.text('Parasite'), findsOneWidget);
      await tap(tester, find.text('Watched'));
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
      await tap(tester, find.byTooltip('Rate Parasite 4 out of 5'));
      expect(find.text('Your rating: 4/5'), findsOneWidget);
      await tap(tester, find.text('Clear rating'));
      expect(find.text('Your rating: Unrated'), findsOneWidget);

      await tap(tester, tab('Search'));
      expect(find.text('Enter a movie title.'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Movie title'),
        '   ',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Search'));
      expect(find.text('Enter a movie title.'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Movie title'))
            .decoration
            ?.errorText,
        'Enter a movie title.',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Movie title'),
        'xyzzy',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Search'));
      expect(find.text('No movies found'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Movie title'),
        '  InTeR  ',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Search'));
      await tap(tester, find.text('Interstellar'));
      expect(find.text('Movie details'), findsOneWidget);
      await tap(tester, find.text('Add to watchlist'));
      expect(find.text('Remove from watchlist'), findsOneWidget);
      await tap(tester, find.byTooltip('Back'));
      expect(find.text('Results for “InTeR”'), findsOneWidget);
      await tap(tester, tab('Watchlist'));
      expect(find.text('2 saved'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Remove').first);
      expect(find.text('1 saved'), findsOneWidget);
      await tap(tester, find.text('Undo'));
      expect(find.text('2 saved'), findsOneWidget);
      expect(find.text('Restored to watchlist'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Remove').first);
      expect(find.text('1 saved'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Remove'));
      expect(find.text('Your watchlist is empty'), findsOneWidget);
    });
  }

  test('Undo does not overwrite a movie that was saved again', () async {
    final repository = MemoryWatchlistRepository();
    final state = WatchlistState(repository, 'first-account');
    addTearDown(state.dispose);
    final movie = demoMovies.first;
    await repository.add(
      'first-account',
      SavedMovie(movie, watched: true, rating: 4),
    );
    await state.load();
    final removed = await state.removeForUndo(movie.id);
    expect(removed, isNotNull);

    await state.add(movie);
    await state.setRating(state.entries.single, 2);
    expect(await state.restore(removed!), isTrue);
    expect(state.entries.single.rating, 2);
    expect(state.entries.single.watched, isFalse);
    final stored = await repository.load('first-account');
    expect(stored.single.rating, 2);
  });

  testWidgets('Undo reports a failed restore and leaves the movie removed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repository = _RestoreFailureRepository();
    await repository.add('demo@example.com', SavedMovie(demoMovies.first));
    final auth = DemoAuthService();
    await auth.signUp('demo@example.com', 'movie123');
    await tester.pumpWidget(
      WatchlistApp(
        auth: auth,
        movies: DemoMovieService(),
        watchlist: repository,
      ),
    );
    await tester.pumpAndSettle();

    await tap(tester, tab('Watchlist'));
    await tap(tester, find.text('Remove'));
    repository.failAdd = true;
    await tap(tester, find.text('Undo'));
    expect(find.text('Your watchlist is empty'), findsOneWidget);
    expect(find.text('Could not restore this movie.'), findsOneWidget);
    expect(await repository.load('demo@example.com'), isEmpty);
  });
}

class _RestoreFailureRepository extends MemoryWatchlistRepository {
  bool failAdd = false;

  @override
  Future<SavedMovie> add(String uid, SavedMovie entry) async {
    if (failAdd) throw StateError('Test database write failure');
    return super.add(uid, entry);
  }
}
