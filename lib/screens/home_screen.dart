import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../services/auth_service.dart';
import '../services/movie_service.dart';
import '../state/watchlist_state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'detail_screen.dart';
import 'discover_screen.dart';
import 'search_screen.dart';
import 'watchlist_screen.dart';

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
  bool _signingOut = false;

  void _selectTab(int index) => setState(() => _tab = index);

  void _openMovie(Movie movie) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => DetailScreen(movieId: movie.id, service: widget.movies),
    ),
  );

  Future<void> _openCredits() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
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

  @override
  Widget build(BuildContext context) {
    final canRefresh = context.select<WatchlistState, bool>(
      (watchlist) => watchlist.canWrite,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(const ['Discover', 'Search', 'Watchlist'][_tab]),
        actions: [
          if (_tab == 2)
            IconButton(
              tooltip: 'Refresh watchlist',
              icon: const Icon(Icons.refresh),
              onPressed: canRefresh && !_signingOut
                  ? () => context.read<WatchlistState>().load()
                  : null,
            ),
          IconButton(
            tooltip: 'Credits',
            icon: const Icon(Icons.info_outline),
            onPressed: _openCredits,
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
          DiscoverScreen(onOpen: _openMovie),
          SearchScreen(
            onOpen: _openMovie,
            service: widget.movies,
            uid: widget.uid,
          ),
          WatchlistScreen(
            onOpen: _openMovie,
            onBrowse: () => _selectTab(0),
            signingOut: _signingOut,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _selectTab,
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
