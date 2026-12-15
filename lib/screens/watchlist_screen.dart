import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../models/saved_movie.dart';
import '../state/watchlist_state.dart';
import '../theme.dart';
import '../widgets.dart';

class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({
    super.key,
    required this.onOpen,
    required this.onBrowse,
    required this.signingOut,
  });

  final void Function(Movie) onOpen;
  final VoidCallback onBrowse;
  final bool signingOut;

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  Future<void> _reportUpdate(Future<bool> operation, String success) async {
    final updated = await operation;
    if (!mounted) return;
    showFeedback(
      context,
      updated ? success : 'Could not update your watchlist. Try again.',
    );
  }

  Future<void> _remove(int movieId) async {
    final watchlist = context.read<WatchlistState>();
    final removed = await watchlist.removeForUndo(movieId);
    if (!mounted || widget.signingOut) return;
    if (removed == null) {
      showFeedback(context, 'Could not remove this movie. Try again.');
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Removed from watchlist'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _undo(watchlist, removed),
          ),
        ),
      );
  }

  Future<void> _undo(WatchlistState watchlist, SavedMovie removed) async {
    if (!mounted || widget.signingOut) return;
    if (watchlist.error != null) {
      await watchlist.load();
      if (!mounted || widget.signingOut) return;
    }
    if (watchlist.contains(removed.movie.id)) {
      showFeedback(context, 'Already in watchlist');
      return;
    }
    final restored = await watchlist.restore(removed);
    if (!mounted || widget.signingOut) return;
    if (restored) {
      showFeedback(context, 'Restored to watchlist');
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Could not restore this movie.'),
        action: SnackBarAction(
          label: 'Retry Undo',
          onPressed: () => _undo(watchlist, removed),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final watchlist = context.watch<WatchlistState>();
    final error = watchlist.error;
    final entries = watchlist.entries;
    return ScreenBody(
      children: [
        Text(
          'Your watchlist',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        if (!watchlist.loading && error == null)
          Text('${entries.length} saved', style: const TextStyle(color: muted)),
        const SizedBox(height: 16),
        if (watchlist.loading)
          const Center(child: CircularProgressIndicator())
        else if (error != null)
          EmptyCard(
            icon: Icons.warning_amber_outlined,
            title: 'Watchlist unavailable',
            message: error,
            action: TextButton(
              onPressed: watchlist.load,
              child: const Text('Retry'),
            ),
          )
        else if (entries.isEmpty)
          EmptyCard(
            icon: Icons.bookmark_border,
            title: 'Your watchlist is empty',
            message: 'Save a movie from Discover to see it here.',
            action: FilledButton(
              onPressed: widget.onBrowse,
              child: const Text('Browse movies'),
            ),
          )
        else
          for (final entry in entries) ...[
            _SavedMovieCard(
              key: ValueKey('saved-${entry.movie.id}'),
              entry: entry,
              onOpen: () => widget.onOpen(entry.movie),
              onWatched: watchlist.canWrite
                  ? (watched) => _reportUpdate(
                      watchlist.setWatched(entry, watched ?? false),
                      'Watch status updated',
                    )
                  : null,
              onRate: watchlist.canWrite
                  ? (rating) => _reportUpdate(
                      watchlist.setRating(entry, rating),
                      rating == null ? 'Rating cleared' : 'Rating saved',
                    )
                  : null,
              onRemove: watchlist.canWrite && !widget.signingOut
                  ? () => _remove(entry.movie.id)
                  : null,
            ),
            const SizedBox(height: gap),
          ],
      ],
    );
  }
}

class _SavedMovieCard extends StatelessWidget {
  const _SavedMovieCard({
    super.key,
    required this.entry,
    required this.onOpen,
    required this.onWatched,
    required this.onRate,
    required this.onRemove,
  });

  final SavedMovie entry;
  final VoidCallback onOpen;
  final ValueChanged<bool?>? onWatched;
  final ValueChanged<int?>? onRate;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final rating = entry.rating;
    final changeRating = onRate;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MovieRow(movie: entry.movie, onOpen: onOpen),
          const Divider(height: 1, color: line),
          CheckboxListTile(
            title: const Text('Watched'),
            value: entry.watched,
            onChanged: onWatched,
            controlAffinity: ListTileControlAffinity.leading,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(gap, 0, gap, gap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rating == null
                      ? 'Your rating: Unrated'
                      : 'Your rating: $rating/5',
                ),
                Wrap(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      IconButton(
                        tooltip: 'Rate ${entry.movie.title} $star out of 5',
                        onPressed: changeRating == null
                            ? null
                            : () => changeRating(star),
                        icon: Icon(
                          star <= (rating ?? 0)
                              ? Icons.star
                              : Icons.star_border,
                          color: blue,
                        ),
                      ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    if (rating != null)
                      TextButton(
                        onPressed: changeRating == null
                            ? null
                            : () => changeRating(null),
                        child: const Text('Clear rating'),
                      ),
                    TextButton.icon(
                      onPressed: onRemove,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Remove'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
