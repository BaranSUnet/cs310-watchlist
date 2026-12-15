import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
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

  Future<void> _toggle(Movie movie, bool saved) async {
    final watchlist = context.read<WatchlistState>();
    final updated = saved
        ? await watchlist.remove(movie.id)
        : await watchlist.add(movie);
    if (!mounted) return;
    showFeedback(
      context,
      !updated
          ? 'Could not update your watchlist. Try again.'
          : saved
          ? 'Removed from watchlist'
          : 'Added to watchlist',
    );
  }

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
        return _movieContent(movie);
      },
    ),
  );

  Widget _movieContent(Movie movie) {
    final watchlist = context.watch<WatchlistState>();
    final saved = watchlist.contains(movie.id);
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
        FilledButton.icon(
          onPressed: watchlist.canWrite ? () => _toggle(movie, saved) : null,
          icon: Icon(
            saved
                ? Icons.bookmark_remove_outlined
                : Icons.bookmark_add_outlined,
          ),
          label: Text(saved ? 'Remove from watchlist' : 'Add to watchlist'),
        ),
        const SizedBox(height: 8),
        const Text(
          'You can rate saved movies in Watchlist.',
          style: TextStyle(color: muted),
        ),
      ],
    );
  }
}
