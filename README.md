# Watchlist

CS310 Mobile Application Development · Group 15

Watchlist is a Flutter app for Android and iOS. Discover movies and save them for later. Swipe right to save, swipe left to skip, or use the matching buttons. Discover filters by genre, release year and TMDB score. Search looks up a movie title with an optional exact release year (1888–2100). Leave the year blank to see matches across all years. The history button shows the five latest valid search attempts for the signed-in account on this device, with title and optional year. Select an entry to repeat its search or use Clear history to remove only the current account’s recent searches. Movie Details fetches the selected movie’s full description. Watchlist shows the saved movies for the current account, with watched status and personal stars.

## Run on Android or iOS

Use Flutter 3.47.9 and Dart 3.13.7. Start an Android emulator or an iOS simulator. The iOS build requires macOS and Xcode.

1. Get a TMDB **API Read Access Token** from your TMDB account settings. Create `.watchlist-config.json` in the repository folder. Put `TMDB_READ_TOKEN` and the token in that file as shown below. Keep the file local and use a development token for local runs.
2. Run `flutter pub get` and `flutter devices`.
3. Run `flutter run -d <device-id> --dart-define-from-file=.watchlist-config.json`, using the device ID from the previous step.
4. Use a dedicated test account. Sign up in the app to create one.

To check sign-up, sign-in and logout alone, run `flutter run -d <device-id>` without the TMDB config file. The movie screens will report a missing token.

```json
{
  "TMDB_READ_TOKEN": "YOUR_OWN_API_READ_ACCESS_TOKEN"
}
```

The Firebase client settings in `lib/firebase_config.dart` select the Android app (`edu.sabanci.cs310.cs310_watchlist`) or iOS app (`edu.sabanci.cs310.cs310Watchlist`) in the same Firebase project. To use another project, register each app using its exact identifier and update its client settings. In that project, enable Email/Password authentication, create the default Cloud Firestore database and publish the contents of `firestore.rules` in the Firestore Rules tab. The rules restrict each watchlist to the account that owns it.

Keep TMDB tokens, Firebase admin keys and account passwords out of Git. A compiled app can contain the token supplied by `--dart-define`, so use a development token for local runs only.

## Data flow

- `lib/services/movie_service.dart` uses `http` to read TMDB. `Movie` and `MovieFilters` are typed models. `CatalogueState` shares Discover data and saves the current account’s filter choices in SharedPreferences. Search and Details call the same movie service.
- `lib/services/auth_service.dart` signs up and signs in with Firebase Authentication. Logout resets the navigation and account state. Select **Remember email** to prefill the email on this device after a successful login or sign-up. Uncheck it to clear the saved address. The preference stores only the email address.
- `lib/services/watchlist_repository.dart` reads and writes saved movies in Cloud Firestore under `users/{uid}/watchlist/{movieId}`. The IDs come from Firebase Authentication and TMDB. `WatchlistState` shares saved movies, ratings and watched status across screens. Previously saved SQLite entries do not transfer to Firestore.

## Checks

- `flutter analyze` checks the Dart source, and `flutter test` runs the unit and widget tests.
- `flutter test -d <device-id> integration_test/screen_preview_test.dart` exercises the watchlist screens with simulated authentication, movie data and storage, including account switching and reloading the app's state.
- On a dedicated test simulator or emulator, run `flutter test -d <device-id> --dart-define=STEP3_LIVE_AUTH_TEST=true integration_test/firebase_auth_test.dart` to exercise Firebase sign-up, logout and sign-in. The test signs out the existing session and creates a disposable user.

This product uses the TMDB API but is not endorsed or certified by TMDB.
