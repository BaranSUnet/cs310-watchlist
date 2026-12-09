# Watchlist

CS310 Mobile Application Development · Group 15

Watchlist is an Android Flutter app for discovering movies and saving them for later. Swipe right to save, swipe left to skip, or use the matching buttons. Discover filters by genre, release year and TMDB score. Search looks up a movie title, and Movie Details fetches the selected movie’s full description. Watchlist shows the saved movies for the current account, with watched status and personal stars.

## Run on Android

Tested toolchain: Flutter 3.47.9 and Dart 3.13.7. Start an Android emulator or connect an Android device with USB debugging enabled.

1. Get a TMDB **API Read Access Token** from your TMDB account settings. Create `.watchlist-config.json` in the repository folder. Put `TMDB_READ_TOKEN` and the token in that file as shown below. Keep the file local and use a development token for local runs.
2. Run `flutter pub get` and `flutter devices`.
3. Run `flutter run -d <device-id> --dart-define-from-file=.watchlist-config.json`, substituting your Android device ID.
4. Use a dedicated test account. Sign up in the app to create one.

To check sign-up, sign-in and logout alone, run `flutter run -d <device-id>` without the TMDB config file. The movie screens will report a missing token.

```json
{
  "TMDB_READ_TOKEN": "YOUR_OWN_API_READ_ACCESS_TOKEN"
}
```

The Android Firebase client configuration for the CS310 project is in `lib/firebase_config.dart`. A separate Firebase project would need its own Android registration for `edu.sabanci.cs310.cs310_watchlist` and Email/Password enabled under Authentication. Do not put TMDB tokens, Firebase admin keys or account passwords in GitHub. `--dart-define` keeps the token out of source control, but a compiled app can contain it. Do not distribute a build made with a personal token.

## Data flow

- `lib/services/movie_service.dart` uses `http` to read TMDB. `Movie` and `MovieFilters` are typed models. `CatalogueState` shares Discover data and saves the current account’s filter choices in SharedPreferences. Search and Details call the same movie service.
- `lib/services/auth_service.dart` signs up and signs in with Firebase Authentication. The session’s user ID controls which screens and local records are accessible. Logout resets the navigation and watchlist state.
- `lib/services/watchlist_repository.dart` creates, reads, updates, and deletes a user’s saved movies through `sqflite`. Records use the Firebase user ID and TMDB movie ID. `WatchlistState` shares saves, ratings, and watched status across screens.
- `flutter analyze` checks the Dart source. `flutter test` runs the model, service and screen tests. `flutter test -d <device-id> integration_test/screen_preview_test.dart` tests the actual SQLite database on Android with simulated authentication and movie data.

This product uses the TMDB API but is not endorsed or certified by TMDB.
