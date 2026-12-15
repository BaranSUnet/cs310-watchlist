import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../models/movie_filters.dart';
import '../state/catalogue_state.dart';
import '../state/watchlist_state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'filter_dialog.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.onOpen});

  final ValueChanged<Movie> onOpen;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final Set<int> _seen = {};
  List<Movie>? _shuffled;
  int _deckRevision = 0;

  void _advance(Movie movie, int deckRevision) {
    if (!mounted || deckRevision != _deckRevision) return;
    setState(() => _seen.add(movie.id));
  }

  Future<bool> _save(Movie movie) async {
    final watchlist = context.read<WatchlistState>();
    final alreadySaved = watchlist.contains(movie.id);
    final saved = await watchlist.add(movie);
    if (!mounted) return false;
    showFeedback(
      context,
      !saved
          ? 'Could not save this movie. Try again.'
          : alreadySaved
          ? 'Already in watchlist'
          : 'Added to watchlist',
    );
    return saved;
  }

  Future<void> _applyFilters(MovieFilters filters) {
    setState(() {
      _deckRevision++;
      _seen.clear();
      _shuffled = null;
    });
    return context.read<CatalogueState>().apply(filters);
  }

  Future<void> _openFilters() async {
    final catalogue = context.read<CatalogueState>();
    final draft = await showDialog<MovieFilters>(
      context: context,
      builder: (_) => FilterDialog(filters: catalogue.filters),
    );
    if (!mounted || draft == null) return;
    await _applyFilters(draft);
  }

  void _shuffleRemaining(List<Movie> remaining) {
    setState(() => _shuffled = remaining..shuffle());
    showFeedback(context, 'Remaining movies shuffled');
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = context.watch<CatalogueState>();
    final canSave = context.select<WatchlistState, bool>(
      (watchlist) => watchlist.canWrite,
    );
    final watchlistError = context.select<WatchlistState, String?>(
      (watchlist) => watchlist.error,
    );
    final deckRevision = _deckRevision;
    final deck = (_shuffled ?? catalogue.movies)
        .where((movie) => !_seen.contains(movie.id))
        .toList();
    final movie = deck.firstOrNull;
    return ScreenBody(
      children: [
        Text(
          'Find your next watch',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Swipe left to skip or right to save.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 16),
        _DiscoverControls(
          summary: catalogue.filters.summary,
          onFilter: catalogue.loading ? null : _openFilters,
          onShuffle: catalogue.loading || deck.length < 2
              ? null
              : () => _shuffleRemaining(deck),
        ),
        const SizedBox(height: gap),
        if (catalogue.settingsWarning case final warning?)
          Text(
            warning,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (watchlistError != null) ...[
          Text(
            watchlistError,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          TextButton.icon(
            onPressed: () => context.read<WatchlistState>().load(),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry watchlist'),
          ),
          const SizedBox(height: gap),
        ],
        if (catalogue.loading)
          const Center(child: CircularProgressIndicator())
        else if (catalogue.error case final error?)
          EmptyCard(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load movies',
            message: error,
            action: TextButton(
              onPressed: catalogue.load,
              child: const Text('Retry'),
            ),
          )
        else if (movie == null)
          EmptyCard(
            icon: Icons.movie_filter_outlined,
            title: catalogue.movies.isEmpty
                ? 'No matching movies in this batch'
                : 'End of this batch',
            message: 'Change your filters or reset to start again.',
            action: TextButton(
              onPressed: () => _applyFilters(const MovieFilters()),
              child: const Text('Reset filters'),
            ),
          )
        else ...[
          KeyedSubtree(
            key: ValueKey(deckRevision),
            child: Dismissible(
              key: ValueKey(movie.id),
              direction: DismissDirection.horizontal,
              resizeDuration: null,
              background: const _SwipeCue(
                label: 'Save',
                icon: Icons.bookmark_add_outlined,
                alignment: Alignment.centerLeft,
              ),
              secondaryBackground: const _SwipeCue(
                label: 'Skip',
                icon: Icons.close,
                alignment: Alignment.centerRight,
              ),
              confirmDismiss: (direction) async =>
                  direction == DismissDirection.endToStart ||
                  (canSave && await _save(movie)),
              onDismissed: (_) => _advance(movie, deckRevision),
              child: _DiscoverMovieCard(
                movie: movie,
                onOpen: () => widget.onOpen(movie),
              ),
            ),
          ),
          const SizedBox(height: gap),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _advance(movie, deckRevision),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Skip'),
                ),
              ),
              const SizedBox(width: gap),
              Expanded(
                child: FilledButton.icon(
                  onPressed: canSave
                      ? () async {
                          if (await _save(movie)) _advance(movie, deckRevision);
                        }
                      : null,
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Save'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _DiscoverControls extends StatelessWidget {
  const _DiscoverControls({
    required this.summary,
    required this.onFilter,
    required this.onShuffle,
  });

  final String summary;
  final VoidCallback? onFilter;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onFilter,
              icon: const Icon(Icons.tune),
              label: const Text('Filters'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onShuffle,
              icon: const Icon(Icons.shuffle),
              label: const Text('Randomize'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(summary, style: const TextStyle(color: muted, fontSize: 12)),
    ],
  );
}

class _DiscoverMovieCard extends StatelessWidget {
  const _DiscoverMovieCard({required this.movie, required this.onOpen});

  final Movie movie;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(gap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Poster(movie: movie, width: double.infinity, height: 255),
          const SizedBox(height: gap),
          Text(movie.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                movie.year == 0
                    ? movie.genre
                    : '${movie.year} · ${movie.genre}',
                style: const TextStyle(color: muted),
              ),
              ScoreBadge(movie: movie),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.chevron_right),
              label: const Text('Details'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SwipeCue extends StatelessWidget {
  const _SwipeCue({
    required this.label,
    required this.icon,
    required this.alignment,
  });

  final String label;
  final IconData icon;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Container(
    alignment: alignment,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: const Color(0xFFFCCCE7),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icon), Text(label)],
    ),
  );
}
