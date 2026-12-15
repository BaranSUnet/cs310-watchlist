import 'dart:async';
import 'dart:convert';

import 'package:cs310_watchlist/models/movie.dart';
import 'package:cs310_watchlist/models/movie_filters.dart';
import 'package:cs310_watchlist/screens/search_screen.dart';
import 'package:cs310_watchlist/services/movie_service.dart';
import 'package:cs310_watchlist/services/search_history.dart';
import 'package:cs310_watchlist/state/catalogue_state.dart';
import 'package:cs310_watchlist/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _title = find.widgetWithText(TextField, 'Movie title');
final _year = find.widgetWithText(TextField, 'Release year (optional)');
final _submit = find.widgetWithText(FilledButton, 'Search');
final _historyButton = find.byTooltip('Recent searches');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('An account change resets the form and rejects old results', (
    tester,
  ) async {
    final oldResult = Completer<http.Response>();
    final requests = <Uri>[];
    final opened = <Movie>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      if (requests.length == 1) return oldResult.future;
      return _movieResponse(2, 'Arrival');
    });
    addTearDown(client.close);
    final service = TmdbMovieService(client: client, token: 'test-only');

    await tester.pumpWidget(_app(service, 'alice', onOpen: opened.add));
    final screenState = tester.state(find.byType(SearchScreen));
    await tester.enterText(_title, 'Dune');
    await tester.enterText(_year, '1984');
    await tester.tap(_submit);
    await tester.pump();
    expect(requests, hasLength(1));

    await tester.pumpWidget(_app(service, 'bob', onOpen: opened.add));
    expect(tester.state(find.byType(SearchScreen)), same(screenState));
    expect(tester.widget<TextField>(_title).controller!.text, isEmpty);
    expect(tester.widget<TextField>(_year).controller!.text, isEmpty);
    await tester.tap(_historyButton);
    await tester.pumpAndSettle();
    expect(find.text('No recent searches yet.'), findsOneWidget);
    expect(find.text('Dune (1984)'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.enterText(_title, 'Arrival');
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    oldResult.complete(_movieResponse(1, 'Dune from the old request'));
    await tester.pumpAndSettle();
    expect(find.text('Results for “Arrival”'), findsOneWidget);
    expect(find.text('Dune from the old request'), findsNothing);
    await tester.tap(find.widgetWithText(MovieRow, 'Arrival'));
    expect(opened.single.id, 2);
    expect(requests.last.queryParameters['primary_release_year'], isNull);
    expect((await SearchHistory('alice').load()).single.label, 'Dune (1984)');
    expect((await SearchHistory('bob').load()).single.label, 'Arrival');
  });

  testWidgets('Invalid history storage reports failure and still searches', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'search_history.alice': 'bad'});
    final client = MockClient((_) async => _movieResponse(1, 'Dune'));
    addTearDown(client.close);
    final service = TmdbMovieService(client: client, token: 'test-only');
    await tester.pumpWidget(_app(service, 'alice'));

    await tester.tap(_historyButton);
    await tester.pumpAndSettle();
    expect(find.text('Could not load search history.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.enterText(_title, 'Dune');
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(find.text('Results for “Dune”'), findsOneWidget);
    expect(find.text('Could not save search history.'), findsOneWidget);
  });

  test(
    'A failed history write does not prevent a clear or later save',
    () async {
      SharedPreferences.setMockInitialValues({'search_history.alice': 'bad'});
      final alice = SearchHistory('alice');
      final bob = SearchHistory('bob');

      final rejected = expectLater(
        alice.remember(const SearchEntry('Old entry', '')),
        throwsA(isA<TypeError>()),
      );
      final clear = SearchHistory('alice').clear();
      final save = alice.remember(const SearchEntry('Dune', '1984'));
      final load = SearchHistory('alice').load();
      await bob.remember(const SearchEntry('Arrival', '2016'));

      await rejected;
      await clear;
      await save;
      expect((await load).single.label, 'Dune (1984)');
      expect((await bob.load()).single.label, 'Arrival (2016)');
    },
  );

  test('Discover can restore filters after a corrected preference', () async {
    SharedPreferences.setMockInitialValues({'discover_filters.alice': '[]'});
    final client = MockClient((_) async => _movieResponse(1, 'Dune'));
    addTearDown(client.close);
    final state = CatalogueState(
      TmdbMovieService(client: client, token: 'test-only'),
      'alice',
    );
    addTearDown(state.dispose);

    await state.load();
    expect(state.settingsWarning, 'Could not restore Discover filters.');
    expect(state.movies.single.title, 'Dune');

    const filters = MovieFilters(genre: 'Sci-Fi', year: 1970);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'discover_filters.alice',
      jsonEncode(filters.toJson()),
    );
    await state.load();
    expect(state.settingsWarning, isNull);
    expect(state.filters.toJson(), filters.toJson());
  });
}

Widget _app(MovieService service, String uid, {ValueChanged<Movie>? onOpen}) =>
    MaterialApp(
      home: Scaffold(
        body: SearchScreen(
          service: service,
          uid: uid,
          onOpen: onOpen ?? (_) {},
        ),
      ),
    );

http.Response _movieResponse(int id, String title) => http.Response(
  jsonEncode({
    'results': [
      {'id': id, 'title': title},
    ],
  }),
  200,
);
