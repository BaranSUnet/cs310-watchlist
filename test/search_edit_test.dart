import 'dart:async';

import 'package:cs310_watchlist/screens/search_screen.dart';
import 'package:cs310_watchlist/services/movie_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Future<void> openSearch(WidgetTester tester, MockClient client) async {
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchScreen(
            service: TmdbMovieService(client: client, token: 'test-only'),
            onOpen: (_) {},
            uid: 'test-user',
          ),
        ),
      ),
    );
  }

  final input = find.widgetWithText(TextField, 'Movie title');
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

  final year = find.widgetWithText(TextField, 'Release year (optional)');

  testWidgets('Dune uses an exact year only when supplied', (tester) async {
    final years = <String?>[];
    await openSearch(
      tester,
      MockClient((request) async {
        final params = request.url.queryParameters;
        expect(params['query'], 'Dune');
        years.add(params['primary_release_year']);
        return http.Response('{"results":[{"id":1,"title":"Dune"}]}', 200);
      }),
    );
    await tester.enterText(input, ' Dune ');
    for (final value in ['1984', '2021', '']) {
      await tester.enterText(year, value);
      await tester.pump();
      expect(find.textContaining('Results for'), findsNothing);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final suffix = value.isEmpty ? '' : ' ($value)';
      expect(find.text('Results for “Dune”$suffix'), findsOneWidget);
    }
    expect(years, ['1984', '2021', null]);
  });

  testWidgets('Bad years and missing titles never send a request', (
    tester,
  ) async {
    var calls = 0;
    await openSearch(
      tester,
      MockClient((request) async {
        calls++;
        return http.Response('{"results":[]}', 200);
      }),
    );
    await tester.enterText(year, '2021');
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Enter a movie title.'), findsOneWidget);
    await tester.enterText(input, 'Dune');
    for (final value in ['1887', '2101', 'abc', '02021', '20']) {
      await tester.enterText(year, value);
      await tester.tap(submit);
      await tester.pump();
      expect(find.text('Enter a year from 1888 to 2100'), findsOneWidget);
    }
    expect(calls, 0);
    for (final value in ['1888', '2100']) {
      await tester.enterText(year, value);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('No movies found'), findsOneWidget);
    }
    expect(calls, 2);
  });

  testWidgets(
    'Changing year ignores late results and retry keeps the new year',
    (tester) async {
      final old = Completer<http.Response>();
      final years = <String?>[];
      await openSearch(
        tester,
        MockClient((request) async {
          years.add(request.url.queryParameters['primary_release_year']);
          if (years.length == 1) return old.future;
          if (years.length == 2) return http.Response('', 500);
          return http.Response('{"results":[]}', 200);
        }),
      );
      await tester.enterText(input, 'Dune');
      await tester.enterText(year, '1984');
      await tester.tap(submit);
      await tester.pump();
      await tester.enterText(year, '2021');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      old.complete(http.Response('{"results":[{"id":1,"title":"Old"}]}', 200));
      await tester.pumpAndSettle();
      expect(find.text('Old'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(years, ['1984', '2021', '2021']);
      expect(find.text('No movies found'), findsOneWidget);
    },
  );

  testWidgets('Recent search repeats the stored title and year', (
    tester,
  ) async {
    final queries = <String>[];
    await openSearch(
      tester,
      MockClient((request) async {
        final params = request.url.queryParameters;
        queries.add('${params['query']}:${params['primary_release_year']}');
        return http.Response('{"results":[]}', 200);
      }),
    );
    await tester.enterText(input, 'Dune');
    await tester.enterText(year, '1984');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.enterText(year, '9999');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Recent searches'));
    await tester.pumpAndSettle();
    expect(find.text('Dune (1984)'), findsOneWidget);
    expect(find.text('Dune (9999)'), findsNothing);
    await tester.tap(find.text('Dune (1984)'));
    await tester.pumpAndSettle();
    expect(queries, ['Dune:1984', 'Dune:1984']);
  });

  testWidgets('Clear history removes saved entries without changing results', (
    tester,
  ) async {
    await openSearch(
      tester,
      MockClient((request) async {
        return http.Response('{"results":[]}', 200);
      }),
    );
    await tester.enterText(input, 'Dune');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Recent searches'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Dune'), findsOneWidget);
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(find.text('No movies found'), findsOneWidget);
    await tester.tap(find.byTooltip('Recent searches'));
    await tester.pumpAndSettle();
    expect(find.text('No recent searches yet.'), findsOneWidget);
    expect(find.text('Clear history'), findsNothing);
  });
}
