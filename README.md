<img align="right" alt="" width="80" src="https://raw.githubusercontent.com/BaranSUnet/cs310-watchlist/c9687b8e309a261f7fec47b39575856549c351e3/assets/images/watchlist-mark.png">

# Watchlist

**CS310 · Mobile Application Development · Group 15**

Swipe right to save a movie or left to skip it. Search by title and year, mark movies as watched, and give them a personal rating from one to five stars.

**[Step 3 Flutter source](https://github.com/BaranSUnet/cs310-watchlist/tree/adar-search-review)** · [Setup guide](https://github.com/BaranSUnet/cs310-watchlist/blob/adar-search-review/README.md) · [Tests](https://github.com/BaranSUnet/cs310-watchlist/tree/adar-search-review/test)

This page is the project guide. The runnable app is on `adar-search-review`. The instructions below use the [reviewed source at `c9687b8`](https://github.com/BaranSUnet/cs310-watchlist/tree/c9687b8e309a261f7fec47b39575856549c351e3).

## Run the mobile app

Use Flutter **3.47.9** and Dart **3.13.7** with an Android emulator or iOS Simulator. For iOS, use Xcode on macOS.

```sh
git clone --branch adar-search-review https://github.com/BaranSUnet/cs310-watchlist.git
cd cs310-watchlist
git switch --detach c9687b8
flutter pub get
```

Sign in to TMDB and copy your [API Read Access Token](https://developer.themoviedb.org/docs/authentication-application) from account settings. Create `.watchlist-config.json` beside `pubspec.yaml` and replace the placeholder below. Keep this file private.

```json
{
  "TMDB_READ_TOKEN": "YOUR_TMDB_READ_ACCESS_TOKEN"
}
```

Start an emulator or simulator, then run the app. If Flutter lists multiple devices, select the mobile device.

```sh
flutter run --dart-define-from-file=.watchlist-config.json
```

Firebase client settings are included. Sign up in the app or log in with a test account. Without the TMDB token, you can check authentication, but movie requests will fail.

## Try it

| Screen | What to try |
| --- | --- |
| Discover | Filter by genre, earliest release year and minimum TMDB score. Shuffle the matches, then swipe right or tap Save. |
| Search | Enter a title and an optional exact year. Reopen a recent search or clear this account’s search history. Each account keeps up to five entries on this device. |
| Watchlist | Mark a film as watched, set a rating, then remove it and tap Undo. Saving the same film twice keeps one entry. |

[TMDB](https://github.com/BaranSUnet/cs310-watchlist/blob/adar-search-review/lib/services/movie_service.dart) supplies movie details and scores out of ten. [Firebase Authentication](https://github.com/BaranSUnet/cs310-watchlist/blob/adar-search-review/lib/services/auth_service.dart) identifies the viewer. [Cloud Firestore](https://github.com/BaranSUnet/cs310-watchlist/blob/adar-search-review/lib/services/watchlist_repository.dart) stores each viewer’s watchlist and personal ratings. [Provider](https://github.com/BaranSUnet/cs310-watchlist/tree/adar-search-review/lib/state) keeps the screens in sync.

Run `flutter analyze` and `flutter test` from the app directory to check the code and run the unit and widget tests.

## Earlier milestones

- [Step 2.2 browser demo](https://baransunet.github.io/cs310-watchlist/) · [Preview instructions](https://github.com/BaranSUnet/cs310-watchlist/tree/step-2.2-review). This version uses sample movies and session-only saves.
- [Original scope, wireframe link and group responsibilities](https://github.com/BaranSUnet/cs310-watchlist/blob/cf84bfbf3e55b333140d95b0215078fef13e4bf1/README.md)

**Group 15** · Baran Aksoy · Adar Doğru · Ozan Barış Turgut

This product uses the TMDB API but is not endorsed or certified by TMDB.
