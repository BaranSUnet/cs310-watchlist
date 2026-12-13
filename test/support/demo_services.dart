import 'dart:async';

import 'package:cs310_watchlist/models/movie.dart';
import 'package:cs310_watchlist/models/movie_filters.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/services/auth_service.dart';
import 'package:cs310_watchlist/services/movie_service.dart';
import 'package:cs310_watchlist/services/watchlist_repository.dart';

// This catalogue and these accounts are used only by tests.
const demoMovies = [
  Movie(
    157336,
    'Interstellar',
    'Sci-Fi',
    2014,
    8.6,
    'A team explores space.',
    '',
  ),
  Movie(496243, 'Parasite', 'Drama', 2019, 8.5, 'Two families meet.', ''),
];

class DemoMovieService implements MovieService {
  @override
  Future<List<Movie>> discover(MovieFilters filters) async =>
      demoMovies.where(filters.matches).toList();

  @override
  Future<List<Movie>> search(String query, {int? year}) async => demoMovies
      .where(
        (movie) =>
            (year == null || year == movie.year) &&
            movie.title.toLowerCase().contains(query.trim().toLowerCase()),
      )
      .toList();

  @override
  Future<Movie> details(int movieId) async =>
      demoMovies.firstWhere((movie) => movie.id == movieId);
}

class DemoAuthService implements AuthService {
  final _events = StreamController<AuthAccount?>.broadcast();
  final Map<String, String> _accounts = {};
  AuthAccount? _active;

  @override
  Stream<AuthAccount?> get session async* {
    yield _active;
    yield* _events.stream;
  }

  @override
  Future<void> login(String email, String password) async {
    if (_accounts[email] != password) {
      throw const AuthFailure('Check your email and password.');
    }
    _change(AuthAccount(email));
  }

  @override
  Future<void> signUp(String email, String password) async {
    if (_accounts.containsKey(email)) {
      throw const AuthFailure('An account already uses this email.');
    }
    _accounts[email] = password;
    _change(AuthAccount(email));
  }

  @override
  Future<void> logout() async => _change(null);

  void _change(AuthAccount? account) {
    _active = account;
    _events.add(account);
  }
}

class MemoryWatchlistRepository implements WatchlistRepository {
  final _data = <String, Map<int, SavedMovie>>{};

  Map<int, SavedMovie> _list(String uid) => _data.putIfAbsent(uid, () => {});

  @override
  Future<List<SavedMovie>> load(String uid) async =>
      _list(uid).values.toList().reversed.toList();

  @override
  Future<SavedMovie> add(String uid, SavedMovie entry) async =>
      _list(uid).putIfAbsent(entry.movie.id, () => entry);

  @override
  Future<SavedMovie> updateWatched(
    String uid,
    int movieId,
    bool watched,
  ) async => _update(
    uid,
    movieId,
    (entry) => SavedMovie(entry.movie, watched: watched, rating: entry.rating),
  );

  @override
  Future<SavedMovie> updateRating(String uid, int movieId, int? rating) async =>
      _update(
        uid,
        movieId,
        (entry) =>
            SavedMovie(entry.movie, watched: entry.watched, rating: rating),
      );

  SavedMovie _update(
    String uid,
    int movieId,
    SavedMovie Function(SavedMovie) change,
  ) {
    final entries = _list(uid);
    final entry = entries[movieId];
    if (entry == null) {
      throw StateError('Cannot update a movie that is not saved.');
    }
    final updated = change(entry);
    entries[movieId] = updated;
    return updated;
  }

  @override
  Future<SavedMovie?> remove(String uid, int movieId) async =>
      _list(uid).remove(movieId);
}
