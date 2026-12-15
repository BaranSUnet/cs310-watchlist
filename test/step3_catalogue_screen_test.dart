import 'dart:async';
import 'dart:convert';

import 'package:cs310_watchlist/main.dart';
import 'package:cs310_watchlist/services/movie_service.dart';
import 'package:cs310_watchlist/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/demo_services.dart';

void main() {
  testWidgets('Search and Details recover from failed requests', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = DemoAuthService();
    await auth.signUp('demo@example.com', 'test-only');
    final olderSearch = Completer<http.Response>();
    const movie = {'id': 157336, 'title': 'Interstellar'};
    var searchRequests = 0;
    var detailRequests = 0;
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/3/discover/movie':
          return _ok({'results': []});
        case '/3/search/movie':
          if (request.url.queryParameters['query'] == 'Earlier') {
            return olderSearch.future;
          }
          searchRequests++;
          if (searchRequests == 1) return http.Response('', 500);
          return _ok({
            'results': [movie],
          });
        case '/3/movie/157336':
          detailRequests++;
          if (detailRequests == 1) return http.Response('', 404);
          return _ok(movie);
        default:
          throw StateError('Unexpected request: ${request.url.path}');
      }
    });
    addTearDown(client.close);
    await tester.pumpWidget(
      WatchlistApp(
        auth: auth,
        movies: TmdbMovieService(client: client, token: 'test-only'),
        watchlist: MemoryWatchlistRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Search'),
      ),
    );
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(FilledButton, 'Search');
    await tester.enterText(
      find.widgetWithText(TextField, 'Movie title'),
      'Earlier',
    );
    await tester.tap(submit);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Movie title'),
      'Interstellar',
    );
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Search unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Results for “Interstellar”'), findsOneWidget);

    olderSearch.complete(
      _ok({
        'results': [
          {'id': 1, 'title': 'Earlier movie'},
        ],
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Earlier movie'), findsNothing);
    await tester.tap(find.widgetWithText(MovieRow, 'Interstellar'));
    await tester.pumpAndSettle();
    expect(find.text('Movie details unavailable'), findsOneWidget);
    expect(find.text('This movie is no longer available.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Interstellar'), findsOneWidget);
    expect(find.text('No description available.'), findsOneWidget);
    expect(searchRequests, 2);
    expect(detailRequests, 2);
  });
}

http.Response _ok(Map<String, dynamic> data) =>
    http.Response(jsonEncode(data), 200);
