import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../models/movie_filters.dart';
import '../services/auth_service.dart';
import '../services/movie_service.dart';
import '../state/catalogue_state.dart';
import '../state/watchlist_state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'detail_screen.dart';
import 'filter_dialog.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.auth,
    required this.movies,
    required this.uid,
  });

  final AuthService auth;
  final String uid;
  final MovieService movies;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  final Set<int> _seen = {};
  List<Movie>? _shuffled;
  bool _signingOut = false;

  void _advance(Movie movie) => setState(() => _seen.add(movie.id));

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

  void _resetDeck() => setState(() {
    _seen.clear();
    _shuffled = null;
  });

  Future<void> _openFilters() async {
    final catalogue = context.read<CatalogueState>();
    final draft = await showDialog<MovieFilters>(
      context: context,
      builder: (_) => FilterDialog(filters: catalogue.filters),
    );
    if (!mounted || draft == null) return;
    _resetDeck();
    await catalogue.apply(draft);
  }

  void _openMovie(Movie movie) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => DetailScreen(movieId: movie.id, service: widget.movies),
    ),
  );

  Future<void> _logout() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await widget.auth.logout();
    } on AuthFailure catch (error) {
      if (mounted) showFeedback(context, error.message);
    } catch (_) {
      if (mounted) showFeedback(context, 'Could not log out. Try again.');
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _reportUpdate(Future<bool> operation, String success) async {
    final updated = await operation;
    if (mounted) {
      showFeedback(
        context,
        updated ? success : 'Could not update your watchlist. Try again.',
      );
    }
  }

  Future<void> _removeWithUndo(int movieId) async {
    final watchlist = context.read<WatchlistState>();
    final entry = await watchlist.removeForUndo(movieId);
    if (!mounted || _signingOut) return;
    if (entry == null) {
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
            onPressed: () async {
              if (!mounted || _signingOut) return;
              if (watchlist.contains(movieId)) {
                showFeedback(context, 'Already in watchlist');
                return;
              }
              final restored = await watchlist.restore(entry);
              if (!mounted || _signingOut) return;
              showFeedback(
                context,
                restored
                    ? 'Restored to watchlist'
                    : 'Could not restore this movie.',
              );
            },
          ),
        ),
      );
  }

  Widget _discover(CatalogueState catalogue, WatchlistState watchlist) {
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
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: catalogue.loading ? null : _openFilters,
                icon: const Icon(Icons.tune),
                label: const Text('Filters'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: catalogue.loading || deck.length < 2
                    ? null
                    : () {
                        setState(() => _shuffled = deck..shuffle());
                        showFeedback(context, 'Remaining movies shuffled');
                      },
                icon: const Icon(Icons.shuffle),
                label: const Text('Randomize'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          catalogue.filters.summary,
          style: const TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: gap),
        if (catalogue.settingsWarning case final warning?)
          Text(
            warning,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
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
            title: 'No more matching movies',
            message: 'Change your filters or reset the list.',
            action: TextButton(
              onPressed: () {
                _resetDeck();
                catalogue.apply(const MovieFilters());
              },
              child: const Text('Reset filters'),
            ),
          )
        else ...[
          Dismissible(
            key: ValueKey(movie.id),
            direction: DismissDirection.horizontal,
            resizeDuration: null,
            background: _swipeCue(
              'Save',
              Icons.bookmark_add_outlined,
              Alignment.centerLeft,
            ),
            secondaryBackground: _swipeCue(
              'Skip',
              Icons.close,
              Alignment.centerRight,
            ),
            confirmDismiss: (direction) async =>
                direction == DismissDirection.endToStart ||
                (watchlist.canWrite && await _save(movie)),
            onDismissed: (_) => _advance(movie),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(gap),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Poster(movie: movie, width: double.infinity, height: 255),
                    const SizedBox(height: gap),
                    Text(
                      movie.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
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
                        onPressed: () => _openMovie(movie),
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('Details'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: gap),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _advance(movie),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Skip'),
                ),
              ),
              const SizedBox(width: gap),
              Expanded(
                child: FilledButton.icon(
                  onPressed: !watchlist.canWrite
                      ? null
                      : () async {
                          if (await _save(movie) && mounted) _advance(movie);
                        },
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

  Widget _swipeCue(String label, IconData icon, Alignment alignment) =>
      Container(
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

  Widget _watchlist(WatchlistState watchlist) => ScreenBody(
    children: [
      Text('Your watchlist', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      if (!watchlist.loading && watchlist.error == null)
        Text(
          '${watchlist.entries.length} saved',
          style: const TextStyle(color: muted),
        ),
      const SizedBox(height: 16),
      if (watchlist.loading)
        const Center(child: CircularProgressIndicator())
      else if (watchlist.error case final error?)
        EmptyCard(
          icon: Icons.warning_amber_outlined,
          title: 'Watchlist unavailable',
          message: error,
          action: TextButton(
            onPressed: watchlist.load,
            child: const Text('Retry'),
          ),
        )
      else if (watchlist.entries.isEmpty)
        EmptyCard(
          icon: Icons.bookmark_border,
          title: 'Your watchlist is empty',
          message: 'Save a movie from Discover to see it here.',
          action: FilledButton(
            onPressed: () => setState(() => _tab = 0),
            child: const Text('Browse movies'),
          ),
        )
      else
        for (final entry in watchlist.entries) ...[
          Card(
            key: ValueKey('saved-${entry.movie.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MovieRow(
                  movie: entry.movie,
                  onOpen: () => _openMovie(entry.movie),
                ),
                const Divider(height: 1, color: line),
                CheckboxListTile(
                  title: const Text('Watched'),
                  value: entry.watched,
                  onChanged: !watchlist.canWrite
                      ? null
                      : (value) => _reportUpdate(
                          watchlist.setWatched(entry, value ?? false),
                          'Watch status updated',
                        ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(gap, 0, gap, gap),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.rating == null
                            ? 'Your rating: Unrated'
                            : 'Your rating: ${entry.rating}/5',
                      ),
                      Wrap(
                        children: [
                          for (int star = 1; star <= 5; star++)
                            IconButton(
                              tooltip:
                                  'Rate ${entry.movie.title} $star out of 5',
                              onPressed: !watchlist.canWrite
                                  ? null
                                  : () => _reportUpdate(
                                      watchlist.setRating(entry, star),
                                      'Rating saved',
                                    ),
                              icon: Icon(
                                star <= (entry.rating ?? 0)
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
                          if (entry.rating != null)
                            TextButton(
                              onPressed: !watchlist.canWrite
                                  ? null
                                  : () => _reportUpdate(
                                      watchlist.setRating(entry, null),
                                      'Rating cleared',
                                    ),
                              child: const Text('Clear rating'),
                            ),
                          TextButton.icon(
                            onPressed: !watchlist.canWrite || _signingOut
                                ? null
                                : () => _removeWithUndo(entry.movie.id),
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
          ),
          const SizedBox(height: gap),
        ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final catalogue = context.watch<CatalogueState>();
    final watchlist = context.watch<WatchlistState>();
    return Scaffold(
      appBar: AppBar(
        title: Text(const ['Discover', 'Search', 'Watchlist'][_tab]),
        actions: [
          if (_tab == 2)
            IconButton(
              tooltip: 'Refresh watchlist',
              icon: const Icon(Icons.refresh),
              onPressed: watchlist.canWrite && !_signingOut
                  ? watchlist.load
                  : null,
            ),
          IconButton(
            tooltip: 'Credits',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Credits'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.asset('assets/images/tmdb.png', width: 85),
                    const SizedBox(height: gap),
                    const Text(
                      'Movie posters from The Movie Database. This product uses the TMDB API but is not endorsed or certified by TMDB.',
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: _signingOut ? null : _logout,
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _discover(catalogue, watchlist),
          SearchScreen(
            onOpen: _openMovie,
            service: widget.movies,
            uid: widget.uid,
          ),
          _watchlist(watchlist),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Discover',
          ),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline),
            selectedIcon: Icon(Icons.bookmark),
            label: 'Watchlist',
          ),
        ],
      ),
    );
  }
}
