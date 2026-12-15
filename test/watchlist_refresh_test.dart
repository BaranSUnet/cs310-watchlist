import 'dart:async';

import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/services/watchlist_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

const _uid = 'refresh@example.com';
final _refresh = find.byWidgetPredicate(
  (widget) => widget is IconButton && widget.tooltip == 'Refresh watchlist',
);

Future<void> _openWatchlist(
  WidgetTester tester,
  _RefreshRepository repository,
) async {
  SharedPreferences.setMockInitialValues({});
  final auth = DemoAuthService();
  await auth.signUp(_uid, 'test-only');
  await tester.pumpWidget(
    WatchlistApp(auth: auth, movies: DemoMovieService(), watchlist: repository),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Watchlist'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('refresh reads the current account from empty and populated', (
    tester,
  ) async {
    final repository = _RefreshRepository();
    await repository.add('other-account', SavedMovie(demoMovies.last));
    await _openWatchlist(tester, repository);
    expect(find.text('Your watchlist is empty'), findsOneWidget);

    await repository.add(_uid, SavedMovie(demoMovies.first, rating: 4));
    await tester.tap(_refresh);
    await tester.pumpAndSettle();
    expect(find.text('Interstellar'), findsOneWidget);
    expect(find.text('Your rating: 4/5'), findsOneWidget);
    expect(find.text('Parasite'), findsNothing);

    await repository.remove(_uid, demoMovies.first.id);
    await tester.tap(_refresh);
    await tester.pumpAndSettle();
    expect(find.text('Your watchlist is empty'), findsOneWidget);
    expect(find.text('Interstellar'), findsNothing);
    expect(repository.loadedUids, [_uid, _uid, _uid]);
  });

  testWidgets('a failed refresh hides stale rows and Retry reloads', (
    tester,
  ) async {
    final repository = _RefreshRepository();
    await repository.add(_uid, SavedMovie(demoMovies.first));
    await _openWatchlist(tester, repository);
    expect(find.text('Interstellar'), findsOneWidget);

    final pendingLoad = Completer<void>();
    repository.pendingLoad = pendingLoad;
    await tester.tap(_refresh);
    await tester.pump();
    expect(tester.widget<IconButton>(_refresh).onPressed, isNull);
    expect(find.text('Interstellar'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    pendingLoad.completeError(StateError('Test read failure'));
    await tester.pumpAndSettle();
    expect(find.text('Watchlist unavailable'), findsOneWidget);
    expect(find.text('Interstellar'), findsNothing);
    expect(tester.widget<IconButton>(_refresh).onPressed, isNull);

    await repository.updateRating(_uid, demoMovies.first.id, 3);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Interstellar'), findsOneWidget);
    expect(find.text('Your rating: 3/5'), findsOneWidget);
    expect(tester.widget<IconButton>(_refresh).onPressed, isNotNull);
    expect(repository.loadedUids, [_uid, _uid, _uid]);
  });

  for (final failRefresh in [false, true]) {
    testWidgets(
      'Undo during refresh keeps the saved movie (read failure: $failRefresh)',
      (tester) async {
        final repository = _RefreshRepository();
        await repository.add(
          _uid,
          SavedMovie(demoMovies.first, watched: true, rating: 4),
        );
        await _openWatchlist(tester, repository);
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();

        final pending = Completer<void>();
        repository.pendingLoad = pending;
        await tester.tap(_refresh);
        await tester.pump();
        await tester.tap(find.text('Undo'));
        await tester.pump();
        expect(await repository.load(_uid), isEmpty);

        if (failRefresh) {
          pending.completeError(StateError('Refresh failed'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Retry Undo'));
        } else {
          pending.complete();
        }
        await tester.pumpAndSettle();
        expect(find.text('Restored to watchlist'), findsOneWidget);
        expect(find.text('Your rating: 4/5'), findsOneWidget);
        expect((await repository.load(_uid)).single.watched, isTrue);
      },
    );
  }

  testWidgets('signing out drops an Undo waiting for refresh', (tester) async {
    final repository = _RefreshRepository();
    await repository.add(_uid, SavedMovie(demoMovies.first));
    await _openWatchlist(tester, repository);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    final pending = Completer<void>();
    repository.pendingLoad = pending;
    await tester.tap(_refresh);
    await tester.pump();
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Watchlist'), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(await repository.load(_uid), isEmpty);
  });

  testWidgets(
    'a read failure after a successful write keeps the acknowledged field',
    (tester) async {
      final repository = _RefreshRepository()..failReadback = true;
      await repository.add(_uid, SavedMovie(demoMovies.first, rating: 2));
      await _openWatchlist(tester, repository);
      await tester.tap(find.text('Watched'));
      await tester.pumpAndSettle();
      expect(find.text('Watch status updated'), findsOneWidget);
      final check = find.byType(CheckboxListTile);
      expect(tester.widget<CheckboxListTile>(check).value, isTrue);
      expect(find.text('Your rating: 2/5'), findsOneWidget);
      await tester.tap(find.byTooltip('Rate Interstellar 4 out of 5'));
      await tester.pumpAndSettle();
      expect(find.text('Your rating: 4/5'), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(check).value, isTrue);
      expect((await repository.load(_uid)).single.rating, 4);
      await tester.tap(find.text('Clear rating'));
      await tester.pumpAndSettle();
      expect(find.text('Your rating: Unrated'), findsOneWidget);
      expect((await repository.load(_uid)).single.rating, isNull);
    },
  );

  testWidgets('refresh is disabled while a watchlist write is pending', (
    tester,
  ) async {
    final repository = _RefreshRepository();
    await repository.add(_uid, SavedMovie(demoMovies.first));
    await _openWatchlist(tester, repository);

    final pendingWrite = Completer<void>();
    repository.pendingWrite = pendingWrite;
    await tester.tap(find.text('Watched'));
    await tester.pump();
    expect(tester.widget<IconButton>(_refresh).onPressed, isNull);
    expect(repository.loadedUids, [_uid]);

    pendingWrite.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(_refresh).onPressed, isNotNull);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
  });
}

class _RefreshRepository extends MemoryWatchlistRepository {
  final loadedUids = <String>[];
  Completer<void>? pendingLoad;
  Completer<void>? pendingWrite;
  bool failReadback = false;

  @override
  Future<List<SavedMovie>> load(String uid) async {
    loadedUids.add(uid);
    final pending = pendingLoad;
    pendingLoad = null;
    if (pending != null) await pending.future;
    return super.load(uid);
  }

  @override
  Future<SavedMovie> updateWatched(
    String uid,
    int movieId,
    bool watched,
  ) async {
    final pending = pendingWrite;
    pendingWrite = null;
    if (pending != null) await pending.future;
    final saved = await super.updateWatched(uid, movieId, watched);
    if (failReadback) throw const SavedWithoutRefresh();
    return saved;
  }

  @override
  Future<SavedMovie> updateRating(String uid, int movieId, int? rating) async {
    final saved = await super.updateRating(uid, movieId, rating);
    if (failReadback) throw const SavedWithoutRefresh();
    return saved;
  }
}
