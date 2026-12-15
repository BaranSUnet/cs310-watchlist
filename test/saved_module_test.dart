import 'dart:async';

import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/screens/watchlist_screen.dart';
import 'package:cs310_watchlist/state/watchlist_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/demo_services.dart';

const _uid = 'first-account';
const _otherUid = 'other-account';

void main() {
  final movie = demoMovies.first;

  testWidgets('a rejected rating preserves the last saved value', (
    tester,
  ) async {
    final repository = _SavedRepository();
    await repository.add(_uid, SavedMovie(movie, rating: 2));
    final watchlist = WatchlistState(repository, _uid);
    addTearDown(watchlist.dispose);
    await watchlist.load();
    await _mount(tester, watchlist);

    final rating = find.byWidgetPredicate(
      (widget) =>
          widget is IconButton &&
          widget.tooltip == 'Rate ${movie.title} 4 out of 5',
    );
    final pending = Completer<void>();
    repository.pendingRating = pending;
    await tester.tap(rating);
    await tester.pump();
    expect(tester.widget<IconButton>(rating).onPressed, isNull);
    expect(find.text('Your rating: 2/5'), findsOneWidget);

    pending.completeError(StateError('Write rejected'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not update your watchlist. Try again.'),
      findsOneWidget,
    );
    expect(find.text('Your rating: 2/5'), findsOneWidget);
    expect((await repository.load(_uid)).single.rating, 2);

    await tester.tap(rating);
    await tester.pumpAndSettle();
    expect(find.text('Rating saved'), findsOneWidget);
    expect(find.text('Your rating: 4/5'), findsOneWidget);
    expect((await repository.load(_uid)).single.rating, 4);
  });

  testWidgets('remove failure keeps the card and a retry can be undone', (
    tester,
  ) async {
    final repository = _SavedRepository()..rejectRemove = true;
    await repository.add(_uid, SavedMovie(movie, watched: true, rating: 3));
    final watchlist = WatchlistState(repository, _uid);
    addTearDown(watchlist.dispose);
    await watchlist.load();
    await _mount(tester, watchlist);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not remove this movie. Try again.'),
      findsOneWidget,
    );
    expect(find.text('1 saved'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);

    repository.rejectRemove = false;
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Your watchlist is empty'), findsOneWidget);
    expect(await repository.load(_uid), isEmpty);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Restored to watchlist'), findsOneWidget);
    expect(find.text('Your rating: 3/5'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
  });

  test('a late load cannot repopulate a disposed account state', () async {
    final repository = _SavedRepository();
    await repository.add(_uid, SavedMovie(movie));
    final first = WatchlistState(repository, _uid);
    final other = WatchlistState(repository, _otherUid);
    addTearDown(other.dispose);

    final pending = Completer<void>();
    repository.pendingLoad = pending;
    final beforeLogout = first.load();
    first.dispose();
    await other.load();
    pending.complete();
    await beforeLogout;

    expect(first.entries, isEmpty);
    expect(other.entries, isEmpty);
    expect(await other.add(demoMovies.last), isTrue);
    expect(other.entries.single.movie.id, demoMovies.last.id);
    expect((await repository.load(_uid)).single.movie.id, movie.id);
  });
}

Future<void> _mount(WidgetTester tester, WatchlistState watchlist) async {
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: watchlist,
      child: MaterialApp(
        home: Scaffold(
          body: WatchlistScreen(
            onOpen: (_) {},
            onBrowse: () {},
            signingOut: false,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _SavedRepository extends MemoryWatchlistRepository {
  Completer<void>? pendingLoad;
  Completer<void>? pendingRating;
  bool rejectRemove = false;

  @override
  Future<List<SavedMovie>> load(String uid) async {
    final pending = pendingLoad;
    pendingLoad = null;
    if (pending != null) await pending.future;
    return List.unmodifiable(await super.load(uid));
  }

  @override
  Future<SavedMovie> updateRating(String uid, int movieId, int? rating) async {
    final pending = pendingRating;
    pendingRating = null;
    if (pending != null) await pending.future;
    return super.updateRating(uid, movieId, rating);
  }

  @override
  Future<SavedMovie?> remove(String uid, int movieId) async {
    if (rejectRemove) throw StateError('Remove rejected');
    return super.remove(uid, movieId);
  }
}
