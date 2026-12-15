import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SearchEntry {
  const SearchEntry(this.title, this.year);

  final String title;
  final String year;

  String get label => year.isEmpty ? title : '$title ($year)';
  int? get releaseYear => int.tryParse(year, radix: 10);

  bool get hasValidYear {
    final number = releaseYear;
    return year.isEmpty ||
        (year.length == 4 &&
            number != null &&
            number >= 1888 &&
            number <= 2100);
  }

  Map<String, String> toJson() => {'title': title, 'year': year};

  static SearchEntry? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final title = json['title'];
    final year = json['year'];
    if (title is! String || title.trim().isEmpty || year is! String) {
      return null;
    }
    final entry = SearchEntry(title.trim(), year);
    return entry.hasValidYear ? entry : null;
  }
}

class SearchHistory {
  SearchHistory(String uid) : _key = 'search_history.$uid';

  // A write can outlive the screen, so instances for one user share a queue.
  static final _pendingWrites = <String, Future<void>>{};
  static const _limit = 5;

  final String _key;

  List<SearchEntry> _read(SharedPreferences prefs) {
    final entries = <SearchEntry>[];
    for (final value in prefs.getStringList(_key) ?? const <String>[]) {
      try {
        final entry = SearchEntry.fromJson(jsonDecode(value));
        if (entry != null) entries.add(entry);
      } on FormatException {
        // Skip an unreadable entry.
      }
      if (entries.length == _limit) break;
    }
    return entries;
  }

  Future<List<SearchEntry>> load() async {
    await _pendingWrites[_key];
    final prefs = await SharedPreferences.getInstance();
    return _read(prefs);
  }

  Future<void> remember(SearchEntry entry) => _write((prefs) async {
    final entries = _read(prefs);
    entries.removeWhere(
      (old) =>
          old.title.toLowerCase() == entry.title.toLowerCase() &&
          old.year == entry.year,
    );
    entries.insert(0, entry);
    final saved = await prefs.setStringList(
      _key,
      entries.take(_limit).map((entry) => jsonEncode(entry.toJson())).toList(),
    );
    if (!saved) throw StateError('Could not save search history.');
  });

  Future<void> clear() => _write((prefs) async {
    if (!await prefs.remove(_key)) {
      throw StateError('Could not clear search history.');
    }
  });

  Future<void> _write(Future<void> Function(SharedPreferences) write) {
    final previous = _pendingWrites[_key] ?? Future<void>.value();
    final operation = previous.then((_) async {
      await write(await SharedPreferences.getInstance());
    });
    // The caller receives its own error, and later writes can still run.
    final settled = operation.then<void>((_) {}, onError: (Object _) {});
    _pendingWrites[_key] = settled;
    return operation.whenComplete(() {
      if (_pendingWrites[_key] == settled) _pendingWrites.remove(_key);
    });
  }
}
