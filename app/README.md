# ArtTaste Flutter app

Cross-platform Flutter client for Android and iOS.

## Status

Phase 5.3 authenticated catalog and recommendations:

- Flutter 3.50 / Dart 3.14 project.
- Android and iOS platform folders.
- Riverpod bootstrap and `go_router`.
- Shared editorial theme.
- Compile-time API base URL configuration.
- Firebase Authentication, user profile, and onboarding flows.
- Read-only Firestore catalog: `Artwork`/`Artist` models, repositories,
  providers, artwork detail, and artist resolution.
- Authenticated `GET /v1/recommendations` feed with recommendation
  explanations and a `/saved` screen.
- Owner-scoped like, dislike, and save controls stored under
  `users/{uid}/interactions/{artworkId}`.
- Dislikes refresh the feed and are filtered by the backend.
- No sponsored, My Art Taste, or interaction-based learning-to-rank behavior.

The catalog, recommendation client, and interactions are tested with fakes and
do not require production Firebase or a live backend.

## Run locally

From the repository root:

```powershell
.\scripts\dev.cmd
cd app
flutter pub get
flutter run
```

The API base URL defaults to `http://10.0.2.2:8000` for the Android emulator. Override it explicitly:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
```

For a physical Android device, use the computer's LAN IP and ensure the firewall allows port 8000.

## Local Firebase Emulator mode

Emulator mode is disabled unless an explicit Dart define enables it:

```powershell
flutter run `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2 `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

- Android Emulator: `FIREBASE_EMULATOR_HOST=10.0.2.2`.
- Physical Android: use the computer's LAN IP.
- iOS simulator: use `127.0.0.1`.

Auth uses port `9099`; Firestore uses port `8080`. When the flag is enabled,
Flutter initializes a dedicated `demo-arttaste` Firebase configuration; it does
not use the production `firebase_options.dart` project. Emulator mode throws in
a release build rather than silently using local endpoints. The normal
production configuration path is unchanged when the flag is absent.

## Catalog, feed, and interactions

- `lib/features/catalog/domain` — `Artwork`, `Artist`, defensive field parsing.
- `lib/features/catalog/data` — read-only Firestore repositories.
- `lib/features/catalog/application` — catalog, artwork lookup, and artist
  lookup providers.
- `lib/features/catalog/presentation` — catalog list, artwork detail, and
  cached image fallback.
- `lib/features/recommendations` — API client and personalized feed.
- `lib/features/interactions` — owner-scoped interaction repository, controls,
  and saved screen.
- `lib/features/home/presentation/home_screen.dart` — authenticated Home now
  renders the recommendation feed.

The Firestore document ID is the canonical `artworkId`/`artistId`. Nullable
metadata is never fabricated. Malformed records are skipped rather than
breaking the whole catalog.

## iOS

The `ios/` folder is generated and maintained. Building or signing it requires macOS and Xcode. See [the iOS notes](../docs/05-ios-notes.md).

## Tests

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

The catalog tests use fake repositories and a fake Firestore implementation;
they do not connect to production Firebase.
