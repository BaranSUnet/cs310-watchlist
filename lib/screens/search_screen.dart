import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../services/movie_service.dart';
import '../services/search_history.dart';
import '../theme.dart';
import '../widgets.dart';
import 'search_history_dialog.dart';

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
  final _title = TextEditingController();
  final _year = TextEditingController();
  late SearchHistory _history = SearchHistory(widget.uid);
  bool _historyOpen = false;

  SearchEntry? _submitted;
  List<Movie> _results = const [];
  String? _failure;
  bool _titleMissing = false;
  bool _invalidYear = false;
  bool _loading = false;
  int _requestId = 0;

  SearchEntry get _input => SearchEntry(_title.text.trim(), _year.text.trim());

  @override
  void didUpdateWidget(SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _history = SearchHistory(widget.uid);
      _historyOpen = false;
      _title.clear();
      _year.clear();
      _titleMissing = false;
      _invalidYear = false;
      _clearResults();
    } else if (oldWidget.service != widget.service) {
      _clearResults();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _year.dispose();
    super.dispose();
  }

  bool _matchesSubmission(SearchEntry entry) =>
      entry.title == _submitted?.title && entry.year == _submitted?.year;

  void _clearResults() {
    // Late responses belong to the fields and account that submitted them.
    _requestId++;
    _submitted = null;
    _results = const [];
    _failure = null;
    _loading = false;
  }

  void _onInputChanged(String _) {
    final entry = _input;
    if (_matchesSubmission(entry)) return;
    setState(() {
      _clearResults();
      if (entry.title.isNotEmpty) _titleMissing = false;
      _invalidYear = false;
    });
  }

  Future<void> _search() async {
    final entry = _input;
    if (_loading && _matchesSubmission(entry)) return;

    setState(() {
      _clearResults();
      _titleMissing = entry.title.isEmpty;
      _invalidYear = !entry.hasValidYear;
      _loading = !_titleMissing && !_invalidYear;
      _submitted = _loading ? entry : null;
    });
    FocusScope.of(context).unfocus();
    if (!_loading) return;

    final request = _requestId;
    final service = widget.service;
    try {
      await _history.remember(entry);
    } catch (_) {
      if (mounted && request == _requestId) {
        showFeedback(context, 'Could not save search history.');
      }
    }
    if (!_isCurrent(request)) return;

    try {
      final results = await service.search(
        entry.title,
        year: entry.releaseYear,
      );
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
    if (_historyOpen) return;
    final history = _history;
    _historyOpen = true;
    final choice = await _pickHistory(history);
    if (!_isCurrentHistory(history) || choice == null) return;

    final entry = choice.entry;
    if (entry == null) {
      await _clearHistory(history);
      return;
    }
    _title.text = entry.title;
    _year.text = entry.year;
    _onInputChanged(entry.title);
    await _search();
  }

  Future<SearchHistoryChoice?> _pickHistory(SearchHistory history) async {
    try {
      final entries = await history.load();
      if (!mounted || !identical(history, _history)) return null;
      return await showDialog<SearchHistoryChoice>(
        context: context,
        builder: (_) => SearchHistoryDialog(entries: entries),
      );
    } catch (_) {
      if (mounted && identical(history, _history)) {
        showFeedback(context, 'Could not load search history.');
      }
      return null;
    } finally {
      if (_isCurrentHistory(history)) _historyOpen = false;
    }
  }

  Future<void> _clearHistory(SearchHistory history) async {
    try {
      await history.clear();
      if (mounted && identical(history, _history)) {
        showFeedback(context, 'Search history cleared.');
      }
    } catch (_) {
      if (mounted && identical(history, _history)) {
        showFeedback(context, 'Could not clear search history.');
      }
    }
  }

  void _showFailure(int request, String message) {
    if (!_isCurrent(request)) return;
    setState(() {
      _failure = message;
      _loading = false;
    });
  }

  bool _isCurrent(int request) => mounted && request == _requestId;

  bool _isCurrentHistory(SearchHistory history) =>
      mounted && identical(history, _history);

  @override
  Widget build(BuildContext context) {
    return ScreenBody(
      children: [
        Text(
          'Search by title',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _title,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Movie title',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Recent searches',
              icon: const Icon(Icons.history),
              onPressed: _openHistory,
            ),
            errorText: _titleMissing ? 'Enter a movie title.' : null,
          ),
          onChanged: _onInputChanged,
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
          onChanged: _onInputChanged,
          onSubmitted: (_) => _search(),
        ),
        const SizedBox(height: gap),
        FilledButton(onPressed: _search, child: const Text('Search')),
        const SizedBox(height: 20),
        ..._buildResults(context),
      ],
    );
  }

  List<Widget> _buildResults(BuildContext context) {
    final submitted = _submitted;
    if (submitted == null) {
      return [
        if (!_titleMissing && _input.title.isEmpty)
          const Text('Enter a movie title.', style: TextStyle(color: muted)),
      ];
    }
    if (_loading) {
      return const [
        Center(
          child: CircularProgressIndicator(
            semanticsLabel: 'Searching for movies',
          ),
        ),
      ];
    }
    final failure = _failure;
    if (failure != null) {
      return [
        EmptyCard(
          icon: Icons.error_outline,
          title: 'Search unavailable',
          message: failure,
          action: TextButton(onPressed: _search, child: const Text('Retry')),
        ),
      ];
    }
    if (_results.isEmpty) {
      return [
        EmptyCard(
          icon: Icons.search_off,
          title: 'No movies found',
          message: submitted.year.isEmpty
              ? 'Try a different movie title.'
              : 'Try another year or clear the year field.',
        ),
      ];
    }
    return [
      Text(
        submitted.year.isEmpty
            ? 'Results for “${submitted.title}”'
            : 'Results for “${submitted.title}” (${submitted.year})',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: gap),
      for (final movie in _results) ...[
        Card(
          child: MovieRow(movie: movie, onOpen: () => widget.onOpen(movie)),
        ),
        const SizedBox(height: gap),
      ],
    ];
  }
}
