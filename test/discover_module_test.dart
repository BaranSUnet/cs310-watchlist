import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/models/movie.dart';
import 'package:cs310_watchlist/models/movie_filters.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/screens/discover_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

const _uid = 'discover@example.com';
const _movies = [
  ...demoMovies,
  Movie(603, 'The Matrix', 'Sci-Fi', 1999, 8.2, 'A simulated world.', ''),
  Movie(38, 'Eternal Sunshine', 'Drama', 2004, 8.1, 'A fading memory.', ''),
];
final _card = find.descendant(
  of: find.byType(DiscoverScreen),
  matching: find.byType(Dismissible),
);

void main() {
  testWidgets(
    'returning to Discover keeps progress and shuffles only unseen movies',
    (tester) async {
      final repository = MemoryWatchlistRepository();
      await _openApp(tester, repository);
      final randomize = find.widgetWithText(OutlinedButton, 'Randomize');
      expect(_currentMovie(tester), _movies[0].id);

      await tester.drag(_card, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(_currentMovie(tester), _movies[1].id);

      await _selectTab(tester, 'Search');
      await _selectTab(tester, 'Watchlist');
      expect(find.text('Your watchlist is empty'), findsOneWidget);
      await tester.tap(find.text('Browse movies'));
      await tester.pumpAndSettle();
      expect(_currentMovie(tester), _movies[1].id);

      await tester.tap(randomize);
      await tester.pumpAndSettle();
      final remaining = <int>[];
      for (var index = 1; index < _movies.length; index++) {
        remaining.add(_currentMovie(tester));
        if (index == _movies.length - 1) {
          expect(tester.widget<OutlinedButton>(randomize).onPressed, isNull);
        }
        await tester.drag(_card, const Offset(-300, 0));
        await tester.pumpAndSettle();
      }
      expect(
        remaining,
        unorderedEquals(_movies.skip(1).map((movie) => movie.id)),
      );
      expect(find.text('No more matching movies'), findsOneWidget);
      expect(await repository.load(_uid), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('right swipe advances only after a successful save', (
    tester,
  ) async {
    final repository = _FailFirstSaveRepository();
    await _openApp(tester, repository);
    await tester.drag(_card, const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(_currentMovie(tester), _movies.first.id);
    expect(find.text('Could not save this movie. Try again.'), findsOneWidget);
    expect(await repository.load(_uid), isEmpty);

    await tester.drag(_card, const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(_currentMovie(tester), _movies[1].id);
    expect(find.text('Added to watchlist'), findsOneWidget);
    expect((await repository.load(_uid)).single.movie.id, _movies.first.id);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openApp(
  WidgetTester tester,
  MemoryWatchlistRepository repository,
) async {
  await tester.binding.setSurfaceSize(const Size(430, 932));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({});
  final auth = DemoAuthService();
  await auth.signUp(_uid, 'test-only');
  await tester.pumpWidget(
    WatchlistApp(auth: auth, movies: _DiscoverMovies(), watchlist: repository),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

int _currentMovie(WidgetTester tester) {
  final card = tester.widget<Dismissible>(_card);
  return (card.key as ValueKey<int>).value;
}

class _DiscoverMovies extends DemoMovieService {
  @override
  Future<List<Movie>> discover(MovieFilters filters) async =>
      _movies.where(filters.matches).toList();
}

class _FailFirstSaveRepository extends MemoryWatchlistRepository {
  bool _shouldFail = true;

  @override
  Future<SavedMovie> add(String uid, SavedMovie entry) async {
    if (_shouldFail) {
      _shouldFail = false;
      throw StateError('Test save failure');
    }
    return super.add(uid, entry);
  }
}
