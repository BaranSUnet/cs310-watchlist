import 'package:flutter/material.dart';

import '../models/movie.dart';
import '../services/movie_service.dart';
import '../theme.dart';
import '../widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.service, required this.onOpen});

  final MovieService service;
  final ValueChanged<Movie> onOpen;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _input = TextEditingController();
  List<Movie> _results = const [];
  String? _query;
  String? _failure;
  bool _blank = false;
  bool _hasDraft = false;
  bool _loading = false;
  int _requestId = 0;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _editQuery(String value) {
    final title = value.trim();
    if (_query == null && !_blank && _hasDraft == title.isNotEmpty) return;
    if (_blank && title.isEmpty) return;
    if (title == _query) return;

    // A response for an edited title must not populate the new draft.
    setState(() {
      _hasDraft = title.isNotEmpty;
      _requestId++;
      _query = null;
      _results = const [];
      _failure = null;
      _loading = false;
      _blank = false;
    });
  }

  Future<void> _search(String value) async {
    final query = value.trim();
    if (_loading && query == _query) return;
    final request = ++_requestId;
    setState(() {
      _blank = query.isEmpty;
      _failure = null;
      _query = _blank ? null : query;
      _results = const [];
      _loading = !_blank;
    });
    FocusScope.of(context).unfocus();
    if (_blank) return;

    try {
      final results = await widget.service.search(query);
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
            errorText: _blank ? 'Enter a movie title.' : null,
          ),
          onChanged: _editQuery,
          onSubmitted: _search,
        ),
        const SizedBox(height: gap),
        FilledButton(
          onPressed: () => _search(_input.text),
          child: const Text('Search'),
        ),
        const SizedBox(height: 20),
        if (query == null) ...[
          if (!_blank && !_hasDraft)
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
            action: TextButton(
              onPressed: () => _search(query),
              child: const Text('Retry'),
            ),
          )
        else if (_results.isEmpty)
          const EmptyCard(
            icon: Icons.search_off,
            title: 'No movies found',
            message: 'Try a different movie title.',
          )
        else ...[
          Text(
            'Results for “$query”',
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
