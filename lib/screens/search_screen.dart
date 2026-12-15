import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../services/movie_service.dart';
import '../services/search_history.dart';
import '../theme.dart';
import '../widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.service,
    required this.onOpen,
    required this.uid,
  });

  final MovieService service;
  final String uid;
  final ValueChanged<Movie> onOpen;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _input = TextEditingController();
  final _year = TextEditingController();
  List<Movie> _results = const [];
  String? _query;
  String? _failure;
  bool _blank = false;
  String _searchedYear = '';
  bool _invalidYear = false;
  bool _loading = false;
  int _requestId = 0;
  late final _history = SearchHistory(widget.uid);

  @override
  void dispose() {
    _input.dispose();
    _year.dispose();
    super.dispose();
  }

  void _editQuery(String _) {
    final title = _input.text.trim();
    final year = _year.text.trim();
    if (title == _query && year == _searchedYear) return;

    // Ignore late responses when either field changes.
    setState(() {
      _requestId++;
      _query = null;
      _results = const [];
      _failure = null;
      _loading = false;
      if (title.isNotEmpty) _blank = false;
      _invalidYear = false;
    });
  }

  Future<void> _search() async {
    final query = _input.text.trim();
    final yearText = _year.text.trim();
    final year = int.tryParse(yearText, radix: 10);
    if (_loading && query == _query && yearText == _searchedYear) return;

    final request = ++_requestId;
    setState(() {
      _blank = query.isEmpty;
      _invalidYear =
          yearText.isNotEmpty &&
          (yearText.length != 4 || year == null || year < 1888 || year > 2100);
      _loading = !_blank && !_invalidYear;
      _query = _loading ? query : null;
      _searchedYear = yearText;
      _failure = null;
      _results = const [];
    });
    FocusScope.of(context).unfocus();
    if (!_loading) return;

    try {
      await _history.remember(SearchEntry(query, yearText));
    } catch (_) {
      if (mounted && request == _requestId) {
        showFeedback(context, 'Could not save search history.');
      }
    }
    if (!_isCurrent(request)) return;

    try {
      final results = await widget.service.search(query, year: year);
      if (!_isCurrent(request)) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } on MovieServiceException catch (error) {
      _showFailure(request, error.message);
    } catch (_) {
      _showFailure(request, 'Could not search for movies. Try again.');
    }
  }

  Future<void> _openHistory() async {
    List<SearchEntry> entries;
    try {
      entries = await _history.load();
    } catch (_) {
      if (mounted) showFeedback(context, 'Could not load search history.');
      return;
    }
    if (!mounted) return;
    var clearRequested = false;
    final entry = await showDialog<SearchEntry>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Recent searches'),
        content: entries.isEmpty
            ? const Text('No recent searches yet.')
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final entry in entries)
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(entry.label),
                        onTap: () => Navigator.pop(context, entry),
                      ),
                  ],
                ),
              ),
        actions: [
          if (entries.isNotEmpty)
            TextButton(
              onPressed: () {
                clearRequested = true;
                Navigator.pop(context);
              },
              child: const Text('Clear history'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (clearRequested) {
      try {
        await _history.clear();
        if (mounted) showFeedback(context, 'Search history cleared.');
      } catch (_) {
        if (mounted) showFeedback(context, 'Could not clear search history.');
      }
      return;
    }
    if (entry == null) return;
    _input.text = entry.title;
    _year.text = entry.year;
    _editQuery(entry.title);
    await _search();
  }

  void _showFailure(int request, String message) {
    if (!_isCurrent(request)) return;
    setState(() {
      _failure = message;
      _loading = false;
    });
  }

  bool _isCurrent(int request) => mounted && request == _requestId;

  @override
  Widget build(BuildContext context) {
    final query = _query;
    final failure = _failure;
    return ScreenBody(
      children: [
        Text(
          'Search by title',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _input,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Movie title',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Recent searches',
              icon: const Icon(Icons.history),
              onPressed: _openHistory,
            ),
            errorText: _blank ? 'Enter a movie title.' : null,
          ),
          onChanged: _editQuery,
          onSubmitted: (_) => _search(),
        ),
        const SizedBox(height: gap),
        TextField(
          controller: _year,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Release year (optional)',
            hintText: 'Any year',
            prefixIcon: const Icon(Icons.calendar_today),
            errorText: _invalidYear ? 'Enter a year from 1888 to 2100' : null,
          ),
          onChanged: _editQuery,
          onSubmitted: (_) => _search(),
        ),
        const SizedBox(height: gap),
        FilledButton(onPressed: _search, child: const Text('Search')),
        const SizedBox(height: 20),
        if (query == null) ...[
          if (!_blank && _input.text.trim().isEmpty)
            const Text('Enter a movie title.', style: TextStyle(color: muted)),
        ] else if (_loading)
          const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Searching for movies',
            ),
          )
        else if (failure != null)
          EmptyCard(
            icon: Icons.error_outline,
            title: 'Search unavailable',
            message: failure,
            action: TextButton(onPressed: _search, child: const Text('Retry')),
          )
        else if (_results.isEmpty)
          EmptyCard(
            icon: Icons.search_off,
            title: 'No movies found',
            message: _searchedYear.isEmpty
                ? 'Try a different movie title.'
                : 'Try another year or clear the year field.',
          )
        else ...[
          Text(
            _searchedYear.isEmpty
                ? 'Results for “$query”'
                : 'Results for “$query” ($_searchedYear)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: gap),
          for (final movie in _results) ...[
            Card(
              child: MovieRow(movie: movie, onOpen: () => widget.onOpen(movie)),
            ),
            const SizedBox(height: gap),
          ],
        ],
      ],
    );
  }
}
