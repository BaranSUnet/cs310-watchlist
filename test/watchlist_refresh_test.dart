import 'dart:async';

import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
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
    return super.updateWatched(uid, movieId, watched);
  }
}
