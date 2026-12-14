import 'package:cs310_watchlist/services/search_history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'Recent searches are capped, deduplicated and account-specific',
    () async {
      final alice = SearchHistory('alice');
      await alice.remember(const SearchEntry('Dune', '1984'));
      await alice.remember(const SearchEntry('Dune', '2021'));
      for (final title in ['Alien', 'Arrival', 'Up', 'Interstellar']) {
        await alice.remember(SearchEntry(title, ''));
      }
      expect((await alice.load()).map((entry) => entry.label), [
        'Interstellar',
        'Up',
        'Arrival',
        'Alien',
        'Dune (2021)',
      ]);
      await alice.remember(const SearchEntry('dune', '2021'));
      await alice.remember(const SearchEntry('Dune', '1984'));
      expect(
        (await SearchHistory('alice').load()).map((entry) => entry.label),
        ['Dune (1984)', 'dune (2021)', 'Interstellar', 'Up', 'Arrival'],
      );
      final bob = SearchHistory('bob');
      expect(await bob.load(), isEmpty);
      await bob.remember(const SearchEntry('Jaws', '1975'));
      expect((await bob.load()).single.label, 'Jaws (1975)');
      expect((await alice.load()).length, 5);
    },
  );

  test('Invalid stored entries are skipped', () async {
    SharedPreferences.setMockInitialValues({
      'search_history.alice': [
        'not json',
        '{"title":"Dune","year":"9999"}',
        '{"title":"Dune","year":"1984"}',
      ],
    });
    expect((await SearchHistory('alice').load()).single.label, 'Dune (1984)');
  });
}
