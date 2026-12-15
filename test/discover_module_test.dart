import 'dart:async';
import 'dart:convert';

import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/models/movie.dart';
import 'package:cs310_watchlist/models/movie_filters.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/screens/discover_screen.dart';
import 'package:cs310_watchlist/services/movie_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
final _filters = find.widgetWithText(OutlinedButton, 'Filters');
final _filterYear = find.widgetWithText(TextFormField, 'Released in or after');
final _saveButton = find.widgetWithText(FilledButton, 'Save');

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
      expect(find.text('End of this batch'), findsOneWidget);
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

  for (final swipe in [false, true]) {
    final action = swipe ? 'right swipe' : 'Save button';
    testWidgets('a pending $action does not consume the new filtered card', (
      tester,
    ) async {
      final repository = _DelayedSaveRepository();
      await _openApp(tester, repository);
      expect(_currentMovie(tester), _movies.first.id);

      if (swipe) {
        await tester.drag(_card, const Offset(300, 0));
        await tester.pumpAndSettle();
      } else {
        await _tap(tester, _saveButton);
      }
      expect(repository.started, isTrue);
      expect(await repository.load(_uid), isEmpty);

      await _tap(tester, _filters);
      await tester.enterText(_filterYear, '2010');
      await _tap(tester, find.text('Apply'));
      expect(find.text('All genres  ·  2010+  ·  Any score'), findsOneWidget);
      expect(_currentMovie(tester), _movies.first.id);

      repository.pendingSave.complete();
      await tester.pumpAndSettle();
      expect(_currentMovie(tester), _movies.first.id);
      expect((await repository.load(_uid)).single.movie.id, _movies.first.id);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Discover retries a failed watchlist load and enables Save', (
    tester,
  ) async {
    final repository = _FailFirstLoadRepository();
    await _openApp(tester, repository);
    expect(find.text('Could not load your watchlist.'), findsOneWidget);
    await tester.scrollUntilVisible(_saveButton, 160);
    expect(tester.widget<FilledButton>(_saveButton).onPressed, isNull);
    await _tap(tester, find.widgetWithText(OutlinedButton, 'Skip'));
    expect(_currentMovie(tester), _movies[1].id);

    final retry = find.text('Retry watchlist');
    await tester.scrollUntilVisible(retry, -160);
    await _tap(tester, retry);
    expect(repository.loadCalls, 2);
    expect(find.text('Could not load your watchlist.'), findsNothing);
    expect(_currentMovie(tester), _movies[1].id);
    await _tap(tester, _saveButton);
    expect((await repository.load(_uid)).single.movie.id, _movies[1].id);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Discover year must be a four-digit decimal year', (
    tester,
  ) async {
    await _openApp(tester, MemoryWatchlistRepository());
    await _tap(tester, _filters);
    for (final invalidYear in ['0x7C6', '+1990', '1990.5', '1887', '2101']) {
      await tester.enterText(_filterYear, invalidYear);
      await _tap(tester, find.text('Apply'));
      expect(find.text('Enter a year from 1888 to 2100'), findsOneWidget);
    }
    await tester.enterText(_filterYear, ' 1990 ');
    await _tap(tester, find.text('Apply'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('All genres  ·  1990+  ·  Any score'), findsOneWidget);
  });

  test('a filter cannot add a genre missing from the response', () {
    final movie = Movie.fromJson({
      'genre_ids': [12, 18],
    }, preferredGenre: 'Sci-Fi');
    expect(movie.genre, 'Adventure');
  });

  testWidgets('a multi-genre card shows the matched genre and ends its batch', (
    tester,
  ) async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(
        jsonEncode({
          'page': 1,
          'total_pages': 2,
          'total_results': 2,
          'results': [
            {
              'id': 603,
              'title': 'Two Genres',
              'genre_ids': [12, 878],
              'release_date': '1999-03-31',
              'vote_average': 8.1,
            },
          ],
        }),
        200,
      );
    });
    addTearDown(client.close);
    await _openApp(
      tester,
      MemoryWatchlistRepository(),
      movies: TmdbMovieService(client: client, token: 'fixture-only'),
    );
    expect(find.text('1999 · Adventure'), findsOneWidget);

    await _tap(tester, _filters);
    await _tap(tester, find.byType(DropdownButton<String>));
    await tester.scrollUntilVisible(
      find.text('Sci-Fi'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _tap(tester, find.text('Sci-Fi').last);
    await _tap(tester, find.text('Apply'));
    expect(requests.last.queryParameters['with_genres'], '878');
    expect(find.text('1999 · Sci-Fi'), findsOneWidget);

    await _tap(tester, find.widgetWithText(OutlinedButton, 'Skip'));
    expect(find.text('End of this batch'), findsOneWidget);
    expect(requests, hasLength(2));
    expect(
      requests.every((uri) => !uri.queryParameters.containsKey('page')),
      isTrue,
    );
  });
}

Future<void> _openApp(
  WidgetTester tester,
  MemoryWatchlistRepository repository, {
  MovieService? movies,
}) async {
  await tester.binding.setSurfaceSize(const Size(430, 932));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({});
  final auth = DemoAuthService();
  await auth.signUp(_uid, 'test-only');
  await tester.pumpWidget(
    WatchlistApp(
      auth: auth,
      movies: movies ?? _DiscoverMovies(),
      watchlist: repository,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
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

class _DelayedSaveRepository extends MemoryWatchlistRepository {
  final pendingSave = Completer<void>();
  bool started = false;

  @override
  Future<SavedMovie> add(String uid, SavedMovie entry) async {
    started = true;
    await pendingSave.future;
    return super.add(uid, entry);
  }
}

class _FailFirstLoadRepository extends MemoryWatchlistRepository {
  int loadCalls = 0;

  @override
  Future<List<SavedMovie>> load(String uid) async {
    loadCalls++;
    if (loadCalls == 1) throw StateError('Test read failure');
    return super.load(uid);
  }
}
