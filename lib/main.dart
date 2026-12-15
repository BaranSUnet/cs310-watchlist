import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'firebase_config.dart';
import 'screens/access_screen.dart';
import 'screens/home_screen.dart';
import 'services/auth_service.dart';
import 'services/movie_service.dart';
import 'services/watchlist_repository.dart';
import 'state/catalogue_state.dart';
import 'state/watchlist_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: configuredFirebaseOptions);
    runApp(
      WatchlistApp(
        auth: FirebaseAuthService(FirebaseAuth.instance),
        movies: TmdbMovieService(client: http.Client()),
        watchlist: FirestoreWatchlistRepository(),
      ),
    );
  } catch (_) {
    runApp(
      _app(
        const _StatusScreen(
          'Could not open Firebase. Check the setup in README.',
        ),
      ),
    );
  }
}

class WatchlistApp extends StatefulWidget {
  const WatchlistApp({
    super.key,
    required this.auth,
    required this.movies,
    required this.watchlist,
  });

  final AuthService auth;
  final MovieService movies;
  final WatchlistRepository watchlist;

  @override
  State<WatchlistApp> createState() => _WatchlistAppState();
}

class _WatchlistAppState extends State<WatchlistApp> {
  late final _session = widget.auth.session;

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthAccount?>(
    stream: _session,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _app(const _StatusScreen('Could not restore your session.'));
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return _app(
          const _StatusScreen('Checking your session', loading: true),
        );
      }
      final account = snapshot.data;
      if (account == null) {
        return _app(AccessScreen(auth: widget.auth));
      }
      // A different session gets a fresh Navigator and fresh shared state.
      return MultiProvider(
        key: ValueKey(account.uid),
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                WatchlistState(widget.watchlist, account.uid)..load(),
          ),
          ChangeNotifierProvider(
            create: (_) => CatalogueState(widget.movies, account.uid)..load(),
          ),
        ],
        child: _app(
          HomeScreen(
            auth: widget.auth,
            movies: widget.movies,
            uid: account.uid,
          ),
        ),
      );
    },
  );
}

MaterialApp _app(Widget home) => MaterialApp(
  title: 'Watchlist',
  debugShowCheckedModeBanner: false,
  theme: watchlistTheme,
  home: home,
);

class _StatusScreen extends StatelessWidget {
  const _StatusScreen(this.message, {this.loading = false});

  final String message;
  final bool loading;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Watchlist')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading) ...[
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
            ],
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}
