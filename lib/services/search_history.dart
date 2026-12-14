import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SearchEntry {
  const SearchEntry(this.title, this.year);

  final String title;
  final String year;

  String get label => year.isEmpty ? title : '$title ($year)';

  Map<String, String> toJson() => {'title': title, 'year': year};

  static SearchEntry? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final title = json['title'];
    final year = json['year'];
    if (title is! String || title.trim().isEmpty || year is! String) {
      return null;
    }
    final number = int.tryParse(year, radix: 10);
    if (year.isNotEmpty &&
        (year.length != 4 ||
            number == null ||
            number < 1888 ||
            number > 2100)) {
      return null;
    }
    return SearchEntry(title.trim(), year);
  }
}

class SearchHistory {
  SearchHistory(String uid) : _key = 'search_history.$uid';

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
      if (entries.length == 5) break;
    }
    return entries;
  }

  Future<List<SearchEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return _read(prefs);
  }

  Future<void> remember(SearchEntry entry) async {
    final prefs = await SharedPreferences.getInstance();
    final entries = _read(prefs);
    entries.removeWhere(
      (old) =>
          old.title.toLowerCase() == entry.title.toLowerCase() &&
          old.year == entry.year,
    );
    entries.insert(0, entry);
    final saved = await prefs.setStringList(
      _key,
      entries.take(5).map((entry) => jsonEncode(entry.toJson())).toList(),
    );
    if (!saved) throw StateError('Could not save search history.');
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key)) {
      throw StateError('Could not clear search history.');
    }
  }
}
