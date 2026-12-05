# ArtTaste

ArtTaste is a Flutter art-discovery application for people who want to move beyond generic “popular art” feeds. It combines explicit taste preferences, artwork metadata, and lightweight interaction signals to build a smaller, more intentional Discover feed.

The project is an academic demonstration, not a deployed consumer service. It includes a Flutter Android/iOS client, a Python/FastAPI recommendation service, Firebase authentication and Firestore data, a curated Met/Commons dataset, and public Cloudflare R2 artwork delivery.

---

## What it does

- Email/password authentication
- Six-step onboarding that captures explicit preferences
- A personalized **For You** section with evidence-based explanations
- **Hidden Gems** for underrepresented artists, movements, and independent works
- Additional discovery sections: **New to ArtTaste**, **Beyond the Familiar**, and **Explore a Feeling**
- Artwork detail pages with museum/Commons attribution and license information
- Like, dislike, and save controls with owner-scoped Firestore persistence
- Saved and liked collection views
- Sponsored demo artwork placement in the feed
- Five profile templates with five accent palettes
- Editable preferences and featured profile artworks
- A pinned `ARTTASTE` header that returns the Discover feed to the top

### Not implemented

- Profile photo upload
- Public profiles, followers, friends, or social graph
- Advertiser/payment dashboard or billing
- Push notifications
- Remote production deployment

The application is currently a local/demo implementation. `render.yaml` is an optional backend configuration reference; no Render service is deployed.

---

## User experience

1. A new user creates an account and completes a guided preference flow covering movements, artwork types, colors, themes, and historical periods.
2. The preferences editor keeps explicit selections separate from inferred taste.
3. Discover loads a bounded feed rather than the entire catalog.
4. Each recommendation explains which preference metadata it matched, or whether it came from fallback.
5. Users can open an artwork, view its metadata and source, like/dislike it, or save it privately.
6. My ArtTaste displays the chosen profile template, featured works, identity summary, and editable preferences.

---

## Recommendation logic

The recommendation service is deterministic and rule-based. It does not use an external model or ML dependency.

### Explicit preferences

- Only categories the user explicitly selected are active.
- An empty category means “not selected”; it is not treated as a positive preference.
- Explicitly excluded artwork types are removed before scoring.
- When an artwork type is selected, that type is ranked ahead of other media. This is a priority, not a claim that every other non-excluded medium is forbidden.

### Likes and dislikes

- Disliked artworks are removed from recommendation candidates.
- A liked artwork is a secondary signal, not a primary preference.
- Liked similarity requires the same artwork type and at least one shared theme or movement.
- The boost is small (maximum 0.06) and applies only to a candidate that already has a positive explicit-preference score.
- Liking a painting portrait therefore cannot boost photography or printmaking portraits.

### Diversity and feed limits

- Maximum For You items: 12
- Maximum items in each additional section: 6
- Feed upper bound: 36
- Hidden Gems also enforces artist/movement/source diversity.
- No artwork is duplicated across sections.
- Pagination reveals a bounded local set and ends with an explicit end-of-feed state.

### Cold start

A user with no preferences or interactions receives deterministic, diverse fallback recommendations rather than an error or the unprocessed catalog.

---

## Architecture

```text
Flutter app
  ├─ Firebase Auth
  ├─ Cloud Firestore
  │    ├─ users/{uid}
  │    ├─ users/{uid}/interactions/{artworkId}
  │    ├─ artworks
  │    └─ artists
  ├─ FastAPI recommendation service
  │    ├─ verifies Firebase ID token
  │    ├─ reads profile/preferences/interactions/catalog
  │    └─ deterministic rule-based ranking
  └─ Cloudflare R2 public artwork image delivery
```

The Flutter client is responsible for presentation, authentication, local profile state, interaction writes, and feed construction. The backend owns authenticated recommendation ranking. Firestore rules enforce owner-scoped user data and read-only catalog access.

---

## Repository layout

The actual backend path is retained because moving it would break Python imports, scripts, and deployment configuration.

```text
ArtTaste-Project/
├── app/                         Flutter client
│   ├── lib/                     Riverpod/GoRouter application code
│   ├── test/                    Widget and domain tests
│   ├── assets/                  Onboarding, sponsored, and branding assets
│   ├── android/                 Android source and Gradle wrapper
│   └── ios/                     iOS Xcode source
├── services/recommendation/     FastAPI recommendation backend
│   ├── app/                     API, scoring, repositories, config
│   ├── tests/                   Backend and scoring tests
│   ├── pyproject.toml
│   └── .env.example             Placeholder configuration
├── data/
│   ├── curated/                 Curated artwork/artist datasets
│   ├── pilots/                  Commons pilot data
│   ├── reports/                 Dataset validation reports
│   ├── scripts/                 Import, validation, R2, and seed tooling
│   └── tests/                   Data-contract tests
├── firebase/
│   ├── firestore.rules
│   ├── firestore.indexes.json
│   ├── firebase.json            Emulator configuration
│   └── tests/                   Rules tests
├── docs/                        Architecture, phase reports, audit/publication reports
├── package.json                 Firebase rules-test tooling
├── render.yaml                  Optional deployment template (not active)
└── README.md
```

---

## Local setup

### Prerequisites

- Flutter 3.50 / Dart 3.14 (or a compatible Flutter installation)
- Android SDK for Android builds; macOS + Xcode for iOS
- Python 3.11+
- Node.js 20+ for Firebase tooling/rules tests
- Firebase CLI and Java for the Firestore emulator
- A Firebase project or the local Firebase emulators

### 1. Flutter app

```powershell
cd app
flutter pub get
```

The Firebase client configuration is intentionally **not committed**:

- `app/lib/firebase_options.dart`
- `app/android/app/google-services.json`
- `app/ios/Runner/GoogleService-Info.plist`
- `app/firebase.json`

Generate the platform configuration locally with FlutterFire:

```powershell
# Install FlutterFire CLI if needed
dart pub global activate flutterfire_cli

# From app/
flutterfire configure
```

Use application/bundle ID `com.arttaste.arttaste`.

For the local emulator, the app can be started without production Firebase credentials:

```powershell
flutter run `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2 `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

On a physical Android device, replace `10.0.2.2` with the computer's LAN IP and use ADB reverse where appropriate.

### 2. Firebase emulators

Install the root tooling and start Auth/Firestore:

```powershell
npm install
npx firebase emulators:start `
  --config firebase/firebase.json `
  --project demo-arttaste `
  --only auth,firestore
```

Emulator ports:

- Auth: `9099`
- Firestore: `8080`
- Emulator UI: `4000`

### 3. Recommendation backend

```powershell
cd services/recommendation
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -e ".[dev]"
Copy-Item .env.example .env
```

For local emulators, set the values from `.env.example`:

```text
ARTTASTE_ENVIRONMENT=development
ARTTASTE_FIREBASE_PROJECT_ID=demo-arttaste
ARTTASTE_FIREBASE_EMULATOR_MODE=true
ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
ARTTASTE_FIRESTORE_EMULATOR_HOST=127.0.0.1:8080
```

Run:

```powershell
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --port 8000
```

For non-emulator development, provide Firebase Admin credentials through an external `GOOGLE_APPLICATION_CREDENTIALS` file. Never commit service-account JSON.

### 4. Data

The canonical curated datasets live under `data/curated/`. Import, validation, and emulator seeding instructions are in [`data/scripts/README.md`](data/scripts/README.md).

Data tooling is not required to run the Flutter unit tests.

---

## Tests

From the repository root:

```powershell
# Flutter
cd app
flutter analyze
flutter test
flutter build apk --debug

# Backend
cd ..\services\recommendation
.\.venv\Scripts\python.exe -m pytest -q

# Data
cd ..\..
$env:PYTHONPATH = "data\scripts"
python -m unittest discover -s data/tests -q

# Firestore rules (Node + emulator)
npm install
npm run test:rules
```

Latest verified baseline in the local development environment:

```text
Flutter tests:       168 passed
Backend tests:        72 passed
Data tests:          135 passed
Firestore rules:      46 passed
Flutter analyze:     No issues
Debug APK build:     Successful
```

The Flutter tests use fakes and do not require production Firebase. The rules tests start and stop the Firestore emulator.

---

## Environment and security

- No `.env` file, service-account JSON, R2 secret, signing key, or Firebase service credential is committed.
- Firebase web/client configuration is generated locally and excluded from Git.
- R2 is used for **public artwork delivery only**. There is no user image upload path, and no R2 write credential is present in Flutter.
- The backend expects secrets through server-side environment/ADC.
- Firestore rules restrict user/profile/interaction documents to the authenticated owner and keep catalog data read-only.

See [`docs/PHASE_8_REPOSITORY_AUDIT.md`](docs/PHASE_8_REPOSITORY_AUDIT.md) for the publication audit and security review.

---

## Artwork data and attribution

Artwork metadata and images come from:

- **The Metropolitan Museum of Art Open Access** dataset
- **Wikimedia Commons** pilot records

Each artwork detail page displays source, credit line, license, and public-domain/attribution information where available. R2 delivery does not replace the original source license or attribution obligations.

The app does not fabricate missing artist, movement, theme, color, period, license, or source metadata.

---

## Documentation

- [`docs/01-architecture.md`](docs/01-architecture.md)
- [`docs/02-data-model.md`](docs/02-data-model.md)
- [`docs/04-environment.md`](docs/04-environment.md)
- [`docs/08-api-contract.md`](docs/08-api-contract.md)
- [`docs/14-content-recommendation.md`](docs/14-content-recommendation.md)
- [`docs/PHASE_7_FEED_PERSONALIZATION_AND_PROFILE_UX.md`](docs/PHASE_7_FEED_PERSONALIZATION_AND_PROFILE_UX.md)
- [`docs/PHASE_8_REPOSITORY_AUDIT.md`](docs/PHASE_8_REPOSITORY_AUDIT.md)

---

## Current limitations

- No profile photo upload; the safe storage path has not been implemented.
- No public/social profiles.
- No payment or advertiser dashboard.
- The repository is verified locally; it is not remotely deployed.
- iOS requires macOS/Xcode and local Firebase configuration.
- The demo uses curated data and local emulators, not a production Firebase project.
