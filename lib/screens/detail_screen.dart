import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../models/saved_movie.dart';
import '../services/movie_service.dart';
import '../state/watchlist_state.dart';
import '../theme.dart';
import '../widgets.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.movieId, required this.service});

  final int movieId;
  final MovieService service;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Future<Movie> _details = widget.service.details(widget.movieId);

  void _retry() => setState(() {
    _details = widget.service.details(widget.movieId);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Movie details')),
    body: FutureBuilder<Movie>(
      future: _details,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final movie = snapshot.data;
        if (movie == null) {
          final error = snapshot.error;
          return ScreenBody(
            children: [
              EmptyCard(
                icon: Icons.movie_outlined,
                title: 'Movie details unavailable',
                message: error is MovieServiceException
                    ? error.message
                    : 'No details were available for this movie.',
                action: TextButton(
                  onPressed: _retry,
                  child: const Text('Retry'),
                ),
              ),
            ],
          );
        }
        return _MovieDetails(movie: movie);
      },
    ),
  );
}

class _MovieDetails extends StatelessWidget {
  const _MovieDetails({required this.movie});
  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return ScreenBody(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Poster(movie: movie, width: 110, height: 164),
            const SizedBox(width: gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movie.title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    movie.year == 0
                        ? movie.genre
                        : '${movie.year} · ${movie.genre}',
                    style: const TextStyle(color: muted),
                  ),
                  const SizedBox(height: gap),
                  ScoreBadge(movie: movie),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text('Overview', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(
          movie.overview.isEmpty ? 'No description available.' : movie.overview,
        ),
        const SizedBox(height: 24),
        _WatchlistControls(movie: movie),
        const SizedBox(height: 8),
        const Text(
          'You can rate saved movies in Watchlist.',
          style: TextStyle(color: muted),
        ),
      ],
    );
  }
}

class _WatchlistControls extends StatelessWidget {
  const _WatchlistControls({required this.movie});
  final Movie movie;

  Future<void> _toggle(BuildContext context, bool saved) async {
    final watchlist = context.read<WatchlistState>();
    final updated = saved
        ? await watchlist.remove(movie.id)
        : await watchlist.add(movie);
    if (!context.mounted) return;
    showFeedback(
      context,
      !updated
          ? 'Could not update your watchlist. Try again.'
          : saved
          ? 'Removed from watchlist'
          : 'Added to watchlist',
    );
  }

  Future<void> _setWatched(
    BuildContext context,
    SavedMovie entry,
    bool watched,
  ) async {
    final updated = await context.read<WatchlistState>().setWatched(
      entry,
      watched,
    );
    if (!context.mounted) return;
    showFeedback(
      context,
      updated
          ? 'Watch status updated'
          : 'Could not confirm watched status. Try again.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = context.watch<WatchlistState>();
    if (list.error != null) {
      return TextButton.icon(
        onPressed: list.load,
        icon: const Icon(Icons.refresh),
        label: const Text('Retry loading watchlist'),
      );
    }
    if (list.loading) return const LinearProgressIndicator();
    final entry = list.entries
        .where((row) => row.movie.id == movie.id)
        .firstOrNull;
    final saved = entry != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (entry != null)
          CheckboxListTile(
            title: const Text('Watched'),
            value: entry.watched,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            onChanged: list.canWrite
                ? (value) => _setWatched(context, entry, value ?? false)
                : null,
          ),
        FilledButton.icon(
          onPressed: list.canWrite ? () => _toggle(context, saved) : null,
          icon: Icon(
            saved
                ? Icons.bookmark_remove_outlined
                : Icons.bookmark_add_outlined,
          ),
          label: Text(saved ? 'Remove from watchlist' : 'Add to watchlist'),
        ),
      ],
    );
  }
}
