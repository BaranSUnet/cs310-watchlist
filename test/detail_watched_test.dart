import 'dart:async';

import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/models/saved_movie.dart';
import 'package:cs310_watchlist/screens/detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

void main() {
  const account = 'detail@example.com';
  const otherAccount = 'other@example.com';
  final movie = demoMovies.first;
  final detailCheckbox = find.descendant(
    of: find.byType(DetailScreen),
    matching: find.byType(CheckboxListTile),
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    expect(finder.hitTestable(), findsOneWidget);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> launch(
    WidgetTester tester,
    MemoryWatchlistRepository repository,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final auth = DemoAuthService();
    await auth.signUp(account, 'movie123');
    await tester.pumpWidget(
      WatchlistApp(
        auth: auth,
        movies: DemoMovieService(),
        watchlist: repository,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openFromWatchlist(WidgetTester tester) async {
    await tap(
      tester,
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Watchlist'),
      ),
    );
    await tap(tester, find.text(movie.title));
  }

  testWidgets('Details saves watched status for the current account', (
    tester,
  ) async {
    final repository = _PendingWatchlistRepository();
    await repository.add(account, SavedMovie(movie, watched: true, rating: 4));
    await repository.add(otherAccount, SavedMovie(movie, watched: true));
    await launch(tester, repository);
    await openFromWatchlist(tester);

    expect(tester.widget<CheckboxListTile>(detailCheckbox).value, isTrue);
    await tester.ensureVisible(detailCheckbox);
    await tester.tap(detailCheckbox);
    await tester.pump();

    final pending = tester.widget<CheckboxListTile>(detailCheckbox);
    expect(pending.value, isTrue);
    expect(pending.onChanged, isNull);
    final removeButton = find.ancestor(
      of: find.text('Remove from watchlist'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(tester.widget<FilledButton>(removeButton).onPressed, isNull);

    repository.finishUpdate.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(detailCheckbox).value, isFalse);
    expect(find.text('Watch status updated'), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    final watchlistCheckbox = find.byType(CheckboxListTile);
    expect(tester.widget<CheckboxListTile>(watchlistCheckbox).value, isFalse);
    expect(find.text('Your rating: 4/5'), findsOneWidget);
    expect((await repository.load(account)).single.watched, isFalse);
    expect((await repository.load(otherAccount)).single.watched, isTrue);
  });

  testWidgets('a failed Details update preserves the stored value', (
    tester,
  ) async {
    final repository = _PendingWatchlistRepository();
    await repository.add(account, SavedMovie(movie));
    await launch(tester, repository);
    await openFromWatchlist(tester);

    expect(tester.widget<CheckboxListTile>(detailCheckbox).value, isFalse);
    await tester.ensureVisible(detailCheckbox);
    await tester.tap(detailCheckbox);
    await tester.pump();
    repository.finishUpdate.completeError(StateError('Test write failure'));
    await tester.pumpAndSettle();

    final checkbox = tester.widget<CheckboxListTile>(detailCheckbox);
    expect(checkbox.value, isFalse);
    expect(checkbox.onChanged, isNotNull);
    expect(find.text('Could not confirm watched status. Try again.'), findsOne);
    expect((await repository.load(account)).single.watched, isFalse);
  });

  testWidgets('Details retries a failed list read before offering changes', (
    tester,
  ) async {
    final repository = _RetryRepository();
    await repository.add(account, SavedMovie(movie, watched: true));
    await launch(tester, repository);
    await tap(tester, find.text('Details'));
    expect(find.text('Add to watchlist'), findsNothing);
    expect(detailCheckbox, findsNothing);
    await tap(tester, find.text('Retry loading watchlist'));
    expect(tester.widget<CheckboxListTile>(detailCheckbox).value, isTrue);
    expect(find.text('Remove from watchlist'), findsOneWidget);
    expect(repository.loads, 2);
  });

  testWidgets('Details shows the toggle only after the movie is saved', (
    tester,
  ) async {
    await launch(tester, MemoryWatchlistRepository());
    await tap(tester, find.text('Details'));

    expect(detailCheckbox, findsNothing);
    await tap(tester, find.text('Add to watchlist'));
    expect(tester.widget<CheckboxListTile>(detailCheckbox).value, isFalse);
    await tap(tester, find.text('Remove from watchlist'));
    expect(detailCheckbox, findsNothing);
  });
}

class _PendingWatchlistRepository extends MemoryWatchlistRepository {
  final finishUpdate = Completer<void>();

  @override
  Future<SavedMovie> updateWatched(
    String uid,
    int movieId,
    bool watched,
  ) async {
    await finishUpdate.future;
    return super.updateWatched(uid, movieId, watched);
  }
}

class _RetryRepository extends MemoryWatchlistRepository {
  int loads = 0;

  @override
  Future<List<SavedMovie>> load(String uid) async {
    loads++;
    if (loads == 1) throw StateError('Simulated network failure');
    return super.load(uid);
  }
}
