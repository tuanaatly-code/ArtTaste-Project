# ArtTaste Flutter client

This directory contains the Flutter application for ArtTaste. See the
[repository README](../README.md) for the complete setup, architecture, data,
and verification instructions.

Current client capabilities:

- Firebase email/password authentication and onboarding
- Editable explicit preferences
- Personalized Discover feed with For You, Hidden Gems, New to ArtTaste,
  Beyond the Familiar, and Explore a Feeling sections
- Artwork detail with source, credit, license, and image attribution
- Like, dislike, and save interactions
- Saved and liked collection views
- Five profile templates with five accent palettes
- Featured profile artworks
- Pinned ArtTaste header that returns the feed to the top

## Local run

```powershell
flutter pub get
flutterfire configure   # generates local, uncommitted Firebase configuration
flutter run
```

For the local emulator:

```powershell
flutter run `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2 `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

## Test

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

Tests use fakes and do not require production Firebase or a live backend.

## Not implemented

- Profile photo upload
- Public/social profiles
- Advertiser/payment dashboard
- Remote deployment
