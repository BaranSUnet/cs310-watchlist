<p align="center"><img src="assets/images/watchlist-mark.png" width="80" alt=""></p>
<h1 align="center">Watchlist</h1>
<p align="center">Find a movie, save it for later and rate it when you’ve watched it.</p>
<p align="center"><a href="#run-the-app">Run the app</a> · <a href="lib/">Flutter source</a> · <a href="#checks">Tests</a> · <a href="#earlier-milestones">Earlier milestones</a></p>

**CS310 Mobile Application Development · Group 15**<br>
Baran Aksoy · Adar Doğru · Ozan Barış Turgut

## Try it

| Screen | What to try |
| --- | --- |
| **Discover** | Pick a genre, an earliest release year and a minimum TMDB score. Shuffle the matches. Swipe right to save or left to skip, or tap the matching button. |
| **Search** | Search for *Interstellar* with the exact year **2014**. Open the result to read the overview. Leave the year blank to search across years. |
| **Watchlist** | Mark a saved movie as watched and give it four stars. Remove it, then tap **Undo** to bring back the movie and its rating. Use **Refresh** to see changes from another session. |

TMDB scores are out of ten. Your own ratings are out of five and belong to your account.

## Run the app

The current mobile app is on `main`. Use Flutter **3.47.9** with Dart **3.13.7**. Start an Android emulator or an iOS Simulator. For iOS, use Xcode on macOS.

```sh
git clone --branch main https://github.com/BaranSUnet/cs310-watchlist.git
cd cs310-watchlist
flutter pub get
flutter devices
```

Copy your **API Read Access Token** from [TMDB settings](https://www.themoviedb.org/settings/api). Create `.watchlist-config.json` beside `pubspec.yaml` and replace the placeholder.

```json
{
  "TMDB_READ_TOKEN": "YOUR_TMDB_READ_ACCESS_TOKEN"
}
```

Replace `DEVICE_ID` with the mobile device ID from `flutter devices`.

```sh
flutter run -d DEVICE_ID --dart-define-from-file=.watchlist-config.json
```

Sign up with a test account or sign in. Firebase client settings are included. Without the TMDB token you can still try authentication, but movie requests will fail.

Keep the configuration file, account passwords and admin keys private. The compiled app can contain the supplied token. Use a development token for local testing.

## How it works

| Component | Responsibility |
| --- | --- |
| [Movie service](lib/services/movie_service.dart) and [models](lib/models/) | Fetch Discover results, title matches and movie details from TMDB. |
| [Authentication](lib/services/auth_service.dart) | Firebase Authentication identifies the signed-in user. Remember email stores only the email address on the device. |
| [Screens](lib/screens/) and [state](lib/state/) | Provider keeps the screens in sync. Each account has its own Discover filters and up to five recent searches on the device. |
| [Watchlist repository](lib/services/watchlist_repository.dart) | Cloud Firestore stores movies, watched status and ratings at `users/{uid}/watchlist/{movieId}`. Saving a movie twice keeps one entry. |

<details>
<summary>Using a separate Firebase project</summary>

Register Android as `edu.sabanci.cs310.cs310_watchlist` and iOS as `edu.sabanci.cs310.cs310Watchlist`. Update the [Firebase client settings](lib/firebase_config.dart), enable Email/Password authentication, create the default Cloud Firestore database and publish the [Firestore rules](firestore.rules). These rules limit each watchlist to its owner. Older SQLite entries do not transfer automatically.

</details>

## Checks

```sh
flutter analyze
flutter test
flutter test -d DEVICE_ID integration_test/screen_preview_test.dart
```

The [unit and widget tests](test/) run locally. The [screen walkthrough](integration_test/screen_preview_test.dart) uses simulated movie, account and storage data on a device.

<details>
<summary>Optional live Firebase authentication check</summary>

Use a dedicated simulator or emulator. This [test](integration_test/firebase_auth_test.dart) signs out the existing session, creates a temporary account and checks sign-up, logout and sign-in.

```sh
flutter test -d DEVICE_ID --dart-define=STEP3_LIVE_AUTH_TEST=true integration_test/firebase_auth_test.dart
```

</details>

## Earlier milestones

- [Step 2.2 browser demo](https://baransunet.github.io/cs310-watchlist/) · [Preview source](https://github.com/BaranSUnet/cs310-watchlist/tree/step-2.2-review). This earlier version uses sample movies and session-only saves.
- [Original scope, wireframes and group responsibilities](https://github.com/BaranSUnet/cs310-watchlist/blob/cf84bfbf3e55b333140d95b0215078fef13e4bf1/README.md)

---

This product uses the TMDB API but is not endorsed or certified by TMDB.
