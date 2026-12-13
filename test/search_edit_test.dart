import 'dart:async';

import 'package:cs310_watchlist/screens/search_screen.dart';
import 'package:cs310_watchlist/services/movie_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  Future<void> openSearch(WidgetTester tester, MockClient client) async {
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchScreen(
            service: TmdbMovieService(client: client, token: 'test-only'),
            onOpen: (_) {},
          ),
        ),
      ),
    );
  }

  final input = find.byType(TextField);
  final submit = find.widgetWithText(FilledButton, 'Search');

  testWidgets('Editing invalidates a slow search before the next submit', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final queries = <String?>[];
    await openSearch(
      tester,
      MockClient((request) async {
        queries.add(request.url.queryParameters['query']);
        return pending.future;
      }),
    );
    await tester.enterText(input, '  Alien  ');
    await tester.tap(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    expect(queries, ['Alien']);
    await tester.enterText(input, 'Arrival');
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    pending.complete(
      http.Response('{"results":[{"id":1,"title":"Alien"}]}', 200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alien'), findsNothing);
    expect(queries, ['Alien']);
  });

  testWidgets('An edited title cannot retry an earlier failed request', (
    tester,
  ) async {
    final queries = <String?>[];
    await openSearch(
      tester,
      MockClient((request) async {
        queries.add(request.url.queryParameters['query']);
        if (queries.length == 1) return http.Response('', 500);
        return http.Response('{"results":[]}', 200);
      }),
    );
    await tester.enterText(input, 'Alien');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    await tester.enterText(input, 'Arrival');
    await tester.pump();
    expect(find.text('Retry'), findsNothing);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(queries, ['Alien', 'Arrival']);
    expect(find.text('No movies found'), findsOneWidget);
    await tester.enterText(input, '');
    await tester.pump();
    expect(find.text('No movies found'), findsNothing);
    expect(find.text('Enter a movie title.'), findsOneWidget);
  });

  testWidgets('Whitespace keeps valid results, a new title clears them', (
    tester,
  ) async {
    var calls = 0;
    await openSearch(
      tester,
      MockClient((request) async {
        calls++;
        return http.Response('{"results":[{"id":1,"title":"Alien"}]}', 200);
      }),
    );
    await tester.enterText(input, 'Alien');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final heading = find.text('Results for “Alien”');
    expect(heading, findsOneWidget);
    await tester.enterText(input, ' Alien  ');
    await tester.pump();
    expect(heading, findsOneWidget);
    await tester.enterText(input, 'Arrival');
    await tester.pump();
    expect(heading, findsNothing);
    expect(calls, 1);
  });
}
