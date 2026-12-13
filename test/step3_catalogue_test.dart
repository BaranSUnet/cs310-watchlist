import 'dart:async';
import 'dart:convert';

import 'package:cs310_watchlist/models/movie.dart';
import 'package:cs310_watchlist/models/movie_filters.dart';
import 'package:cs310_watchlist/services/movie_service.dart';
import 'package:cs310_watchlist/state/catalogue_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _movieJson = {
  'id': 157336,
  'title': 'Interstellar',
  'genre_ids': [878, 12],
  'release_date': '2014-11-05',
  'vote_average': 8.5,
  'overview': 'A team travels beyond Earth.',
  'poster_path': '/poster.jpg',
};

final _interstellar = Movie.fromJson(_movieJson);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('movie data round-trips and safely handles missing details', () {
    expect(_interstellar.genre, 'Sci-Fi');
    expect(_interstellar.year, 2014);
    expect(_interstellar.scoreText, '8.5');
    expect(
      _interstellar.posterUrl,
      'https://image.tmdb.org/t/p/w500/poster.jpg',
    );
    final copy = Movie.fromJson(_interstellar.toJson());
    expect(copy.toJson(), _interstellar.toJson());

    final partial = Movie.fromJson({
      'id': 3,
      'title': null,
      'vote_average': 'bad',
    });
    expect(partial.title, 'Untitled movie');
    expect(partial.year, 0);
    expect(partial.score, 0);
    expect(partial.posterUrl, isEmpty);
  });

  test(
    'TMDB service sends filters, trimmed title, and numeric details ID',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final json = request.url.path == '/3/movie/157336'
            ? _movieJson
            : {
                'results': [_movieJson],
              };
        return http.Response(jsonEncode(json), 200);
      });
      final service = TmdbMovieService(
        client: client,
        token: 'test-read-token',
      );
      const filters = MovieFilters(genre: 'Sci-Fi', year: 2010, score: 8);

      expect((await service.discover(filters)).single.title, 'Interstellar');
      expect((await service.search('  Interstellar  ')).single.id, 157336);
      expect((await service.details(157336)).overview, _interstellar.overview);
      expect(requests[0].url.path, '/3/discover/movie');
      expect(
        requests[0].url.queryParameters,
        containsPair('with_genres', '878'),
      );
      expect(
        requests[0].url.queryParameters,
        containsPair('primary_release_date.gte', '2010-01-01'),
      );
      expect(
        requests[0].url.queryParameters,
        containsPair('vote_average.gte', '8.0'),
      );
      expect(requests[1].url.path, '/3/search/movie');
      expect(requests[1].url.queryParameters['query'], 'Interstellar');
      expect(requests[2].url.path, '/3/movie/157336');
      expect(requests[0].headers['authorization'], 'Bearer test-read-token');
      expect(await service.search('  '), isEmpty);
      expect(requests, hasLength(3));
    },
  );

  test(
    'TMDB service handles failed HTTP status and invalid response',
    () async {
      final statusClient = MockClient(
        (_) async => http.Response('private response', 401),
      );
      final statusService = TmdbMovieService(
        client: statusClient,
        token: 'test',
      );
      final invalidClient = MockClient(
        (_) async => http.Response('{"bad": true}', 200),
      );
      final invalidService = TmdbMovieService(
        client: invalidClient,
        token: 'test',
      );

      await expectLater(
        statusService.search('Interstellar'),
        throwsA(
          isA<MovieServiceException>().having(
            (error) => error.message,
            'message',
            contains('rejected'),
          ),
        ),
      );
      await expectLater(
        invalidService.discover(const MovieFilters()),
        throwsA(
          isA<MovieServiceException>().having(
            (error) => error.message,
            'message',
            contains('unexpected'),
          ),
        ),
      );
    },
  );

  test(
    'Discover restores the most recent filters and retries a failed load',
    () async {
      SharedPreferences.setMockInitialValues({});
      final source = _FakeMovieService();
      final catalogue = CatalogueState(source, 'first-user');
      await catalogue.apply(
        const MovieFilters(genre: 'Sci-Fi', year: 2010, score: 8),
      );
      catalogue.dispose();

      final secondAccount = CatalogueState(source, 'second-user');
      await secondAccount.load();
      expect(secondAccount.filters.genre, 'All genres');
      secondAccount.dispose();

      final reopened = CatalogueState(source, 'first-user');
      final loading = reopened.load();
      expect(reopened.loading, isTrue);
      await loading;
      expect(reopened.filters.genre, 'Sci-Fi');
      expect(source.latestFilters.year, 2010);
      expect(source.latestFilters.score, 8);
      expect(reopened.movies.single.id, 157336);

      source.fail = true;
      await reopened.load();
      expect(reopened.loading, isFalse);
      expect(reopened.error, 'Test failure');
      expect(reopened.movies, isEmpty);

      source.fail = false;
      await reopened.load();
      expect(reopened.error, isNull);
      expect(reopened.movies.single.title, 'Interstellar');
      reopened.dispose();
    },
  );

  test('a slower Discover request cannot replace newer results', () async {
    SharedPreferences.setMockInitialValues({});
    final firstResponse = Completer<List<Movie>>();
    final secondResponse = Completer<List<Movie>>();
    final source = _FakeMovieService(
      fetch: (filters) => filters.genre == 'Drama'
          ? firstResponse.future
          : secondResponse.future,
    );
    final catalogue = CatalogueState(source, 'first-user');

    final first = catalogue.apply(const MovieFilters(genre: 'Drama'));
    final second = catalogue.apply(const MovieFilters(genre: 'Sci-Fi'));
    secondResponse.complete([_interstellar]);
    await second;
    firstResponse.complete([]);
    await first;

    expect(catalogue.filters.genre, 'Sci-Fi');
    expect(catalogue.movies.single.id, _interstellar.id);
    catalogue.dispose();
  });

  test(
    'a reopened account restores its latest pending filter choice',
    () async {
      SharedPreferences.setMockInitialValues({});
      final original = CatalogueState(_FakeMovieService(), 'first-user');
      final firstSave = original.apply(const MovieFilters(genre: 'Drama'));
      final lastSave = original.apply(const MovieFilters(genre: 'Sci-Fi'));
      original.dispose();

      final source = _FakeMovieService();
      final reopened = CatalogueState(source, 'first-user');
      addTearDown(reopened.dispose);
      await reopened.load();
      await Future.wait([firstSave, lastSave]);

      expect(reopened.filters.genre, 'Sci-Fi');
      expect(source.latestFilters.genre, 'Sci-Fi');
    },
  );
}

class _FakeMovieService implements MovieService {
  _FakeMovieService({this.fetch});

  final Future<List<Movie>> Function(MovieFilters)? fetch;
  late MovieFilters latestFilters;
  bool fail = false;

  @override
  Future<List<Movie>> discover(MovieFilters filters) async {
    latestFilters = filters;
    if (fail) throw const MovieServiceException('Test failure');
    final load = fetch;
    return load == null ? [_interstellar] : load(filters);
  }

  @override
  Future<List<Movie>> search(String query, {int? year}) =>
      throw UnimplementedError();

  @override
  Future<Movie> details(int movieId) => throw UnimplementedError();
}
