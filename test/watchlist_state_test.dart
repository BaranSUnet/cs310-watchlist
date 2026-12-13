import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/state/watchlist_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_services.dart';

void main() {
  final movie = demoMovies.first;

  test('saved movie maps round-trip watched status and rating', () {
    final entry = SavedMovie(movie, watched: true, rating: 4);
    final fields = entry.toMap();
    expect(fields['watched'], true);
    expect(SavedMovie.fromMap(fields)?.movie.id, movie.id);
    expect(SavedMovie.fromMap(fields)?.rating, 4);
    expect(SavedMovie.fromMap({...fields, 'watched': 1})?.watched, isTrue);
  });

  test('saved movie maps tolerate missing and malformed fields', () {
    expect(SavedMovie.fromMap({'movie_id': null}), isNull);
    expect(SavedMovie.fromMap({'movie_id': 'invalid'}), isNull);
    expect(SavedMovie.fromMap({'movie_id': 0}), isNull);
    expect(
      SavedMovie.fromMap({'movie_id': movie.id, 'rating': null})?.rating,
      isNull,
    );

    final parsed = SavedMovie.fromMap({
      'movie_id': movie.id,
      'title': false,
      'genre': null,
      'release_year': 'unknown',
      'score': [],
      'rating': 'bad rating',
      'watched': null,
    })!;
    expect(parsed.movie.id, movie.id);
    expect(parsed.movie.title, 'Untitled movie');
    expect(parsed.movie.year, 0);
    expect(parsed.movie.score, 0);
    expect(parsed.rating, isNull);
    expect(parsed.watched, isFalse);
  });

  test(
    'loads changes on a new session and isolates separate accounts',
    () async {
      final repository = MemoryWatchlistRepository();
      final watchlist = WatchlistState(repository, 'first-account');
      final newSession = WatchlistState(repository, 'first-account');
      final otherAccount = WatchlistState(repository, 'other-account');
      addTearDown(watchlist.dispose);
      addTearDown(newSession.dispose);
      addTearDown(otherAccount.dispose);

      await watchlist.load();
      expect(await watchlist.add(movie), isTrue);
      expect(await watchlist.add(movie), isTrue);
      final initiallySaved = watchlist.entries.single;
      expect(await watchlist.setWatched(initiallySaved, true), isTrue);
      expect(await watchlist.setRating(initiallySaved, 4), isTrue);
      expect(watchlist.entries.single.watched, isTrue);

      await newSession.load();
      await otherAccount.load();
      expect(newSession.entries.single.rating, 4);
      expect(otherAccount.entries, isEmpty);

      expect(await otherAccount.add(movie), isTrue);
      expect(await newSession.remove(movie.id), isTrue);
      await watchlist.load();
      await otherAccount.load();
      expect(watchlist.entries, isEmpty);
      expect(otherAccount.entries.single.rating, isNull);
    },
  );

  test(
    'stale sessions update only their chosen field and get both stored values',
    () async {
      final repository = MemoryWatchlistRepository();
      final first = WatchlistState(repository, 'account');
      final second = WatchlistState(repository, 'account');
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      await repository.add('account', SavedMovie(movie));
      await first.load();
      await second.load();
      expect(await first.setRating(first.entries.single, 4), isTrue);
      expect(second.entries.single.rating, isNull);

      expect(await second.setWatched(second.entries.single, true), isTrue);
      expect(second.entries.single.rating, 4);
      expect(second.entries.single.watched, isTrue);
      expect(first.entries.single.watched, isFalse);

      expect(await first.setRating(first.entries.single, null), isTrue);
      expect(first.entries.single.rating, isNull);
      expect(first.entries.single.watched, isTrue);
      final stored = (await repository.load('account')).single;
      expect(stored.rating, isNull);
      expect(stored.watched, isTrue);
    },
  );

  test(
    'Undo restores stored details and respects an existing record',
    () async {
      final repository = MemoryWatchlistRepository();
      final watchlist = WatchlistState(repository, 'account');
      addTearDown(watchlist.dispose);

      await repository.add('account', SavedMovie(movie, rating: 1));
      await watchlist.load();
      await repository.updateWatched('account', movie.id, true);
      await repository.updateRating('account', movie.id, 5);

      final removed = (await watchlist.removeForUndo(movie.id))!;
      expect(watchlist.entries, isEmpty);
      expect(removed.watched, isTrue);
      expect(removed.rating, 5);
      expect(await watchlist.restore(removed), isTrue);
      expect((await repository.load('account')).single.rating, 5);

      await watchlist.removeForUndo(movie.id);
      await repository.add('account', SavedMovie(movie, rating: 2));
      expect(await watchlist.restore(removed), isTrue);
      expect(watchlist.entries.single.rating, 2);
      expect(watchlist.entries.single.watched, isFalse);
    },
  );

  test('load and save failures leave the app able to retry', () async {
    final repository = _FailingWatchlistRepository();
    final watchlist = WatchlistState(repository, 'account');
    addTearDown(watchlist.dispose);

    await watchlist.load();
    expect(watchlist.loading, isFalse);
    expect(watchlist.error, 'Could not load your watchlist.');
    expect(watchlist.canWrite, isFalse);

    repository.failLoad = false;
    await watchlist.load();
    expect(watchlist.error, isNull);
    expect(await watchlist.add(movie), isFalse);
    expect(watchlist.entries, isEmpty);
    expect(watchlist.canWrite, isTrue);

    repository.failAdd = false;
    expect(await watchlist.add(movie), isTrue);
    expect(watchlist.entries.single.movie.id, movie.id);
  });
}

class _FailingWatchlistRepository extends MemoryWatchlistRepository {
  bool failLoad = true;
  bool failAdd = true;

  @override
  Future<List<SavedMovie>> load(String uid) async {
    if (failLoad) throw StateError('Load unavailable');
    return super.load(uid);
  }

  @override
  Future<SavedMovie> add(String uid, SavedMovie entry) async {
    if (failAdd) throw StateError('Save unavailable');
    return super.add(uid, entry);
  }
}
