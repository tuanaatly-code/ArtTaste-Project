# ArtTaste: A Personalized Art Discovery System

**Final Technical Project Report**  
**Date:** 2026-12-01  
**Project type:** Computer Engineering course project  
**Implementation status:** Local demonstration complete; not deployed to production

---

## 1. Introduction

### 1.1 What ArtTaste Is

ArtTaste is a mobile art-discovery application that builds a personalized entry point into an artwork collection and then deliberately leaves room for exploration. Users register, complete a short visual onboarding process, and receive recommendations based on explicit preferences. They can like, dislike, save, and inspect artworks; edit their preferences later; and view a central personal profile.

The application is implemented as a Flutter client connected to Firebase Authentication, Cloud Firestore, a Python/FastAPI recommendation service, and Cloudflare R2 image delivery. It is currently operated as a **local demonstration environment** using Firebase Emulators and a locally running API.

### 1.2 Problem Addressed

Conventional recommendation interfaces can become self-reinforcing: they show more of what a user already knows and gradually narrow the range of content encountered. Art catalogues often have the opposite problem: they provide large collections without a meaningful starting point for a new user.

ArtTaste addresses both issues by combining:

1. explicit, editable user preferences;
2. transparent content-based ranking;
3. separate discovery sections that are not merely lower-ranked personalized results;
4. provenance and attribution metadata for artworks.

### 1.3 Central Philosophy

> Personalization should help users discover unfamiliar artists and artworks, not restrict them to existing preferences.

For You is therefore a **ranking**, not a hard filter. Strong matches are prioritized, but the feed also contains works connected to the user's taste through shared metadata, works new to the catalog, and thematic explorations.

### 1.4 Target Users

- Users who want a guided starting point in art discovery.
- Users who want to move beyond a small set of familiar artists or movements.
- Students and demonstration audiences evaluating a content-based recommender.
- Future maintainers who need an explainable and testable architecture.

### 1.5 Project Goals

- Provide a complete authentication and profile experience.
- Store explicit preferences without deriving unsupported psychological claims.
- Serve ranked recommendations from a separate backend.
- Keep ranking deterministic and explainable.
- Preserve discovery and interaction features.
- Demonstrate a realistic but safe local environment rather than claiming a production deployment.

---

## 2. System Overview

### 2.1 Main Features

- Email/password registration and login
- Six-step onboarding with visual examples
- Editable My Preferences
- Personalized For You recommendations
- New to ArtTaste, Beyond the Familiar, and Explore a Feeling sections
- Instagram-style artwork posts
- Like, dislike, save, and artwork-detail interactions
- Saved/Liked collection
- My ArtTaste profile
- Rule-based ArtTaste Identity
- Sponsored demo artwork with a separate label
- Source, license, and attribution display

### 2.2 User Journey

```text
Register / Sign in
        ↓
Onboarding: movements, types, colors, themes, periods, exclusions
        ↓
Preferences saved to Firestore
        ↓
Discover feed loads catalog and recommendations
        ↓
For You + discovery sections
        ↓
Like / dislike / save / open detail
        ↓
Profile → preferences, collection, identity, account
```

### 2.3 High-Level Architecture

```mermaid
flowchart LR
    U[User] --> APP[Flutter Android App]
    APP -->|Email/password| AUTH[Firebase Authentication]
    APP -->|Profile, catalog, interactions| DB[Cloud Firestore]
    APP -->|Bearer Firebase ID token| API[FastAPI Recommendation Service]
    API -->|Verify ID token| AUTH
    API -->|Read profile, catalog, dislikes| DB
    API -->|Ranked items + explanations| APP
    APP -->|HTTPS image request| R2[Cloudflare R2]
    R2 -->|JPEG/PNG/WebP| APP
```

### 2.4 Component Responsibilities

| Component | Responsibility |
|---|---|
| Flutter client | UI, navigation, state, auth session, Firestore access, API calls, image rendering |
| Firebase Auth | Account identity and signed-in state |
| Cloud Firestore | User profile, preferences, artworks, artists, interactions |
| FastAPI | Authenticated recommendation endpoint, validation, scoring orchestration |
| Recommendation engine | Deterministic weighted scoring, filtering, diversity, fallback |
| Cloudflare R2 | Public image delivery separated from structured metadata |
| Firebase Emulators | Local Auth/Firestore for development and classroom demonstration |

---

## 3. Technology Stack

| Technology | Role in ArtTaste |
|---|---|
| Flutter 3.50 / Dart 3.14 | Cross-platform client and UI |
| Riverpod 3.x | Provider-based state management and repository access |
| GoRouter 18.x | Declarative routes and authentication redirects |
| Firebase Authentication | Email/password identity and ID tokens |
| Cloud Firestore | Profiles, preferences, catalog, interactions |
| Firebase Emulator Suite | Local Auth/Firestore without production access |
| Python 3.11 / FastAPI | Recommendation API |
| Pydantic | Request, response, profile, and artwork validation |
| Firebase Admin SDK | Token verification and Firestore access in FastAPI |
| Cloudflare R2 | Artwork image hosting and public delivery |
| cached_network_image | Network image caching and placeholders |
| pytest / unittest / node:test | Backend, data, and Firestore-rules testing |

The client uses `http` for API communication, `intl` for formatting, and `fake_cloud_firestore` in selected tests. The backend intentionally uses a small dependency set.

### 3.1 Why These Technologies

- Flutter provides one codebase for Android and iOS.
- Riverpod permits explicit dependency injection and testable repository boundaries.
- GoRouter centralizes auth/onboarding routing.
- Firebase supplies authentication and a document database suitable for profile and interaction data.
- FastAPI keeps recommendation logic outside the mobile client and exposes it through a typed HTTP interface.
- R2 separates image delivery from Firestore document storage.

---

## 4. Frontend Architecture

### 4.1 Structure

```text
app/lib/
├── app/                  app shell, router, theme
├── core/                 config, constants, errors, async helpers
└── features/
    ├── auth/
    ├── onboarding/
    ├── catalog/
    ├── recommendations/
    ├── interactions/
    ├── profile/
    ├── preferences/
    ├── home/
    ├── splash/
    └── debug/
```

Each feature generally separates presentation, application/providers, domain models, and data repositories.

### 4.2 Entry Point and Initialization

**Listing 1. Flutter application initialization**

Source: `app/lib/main.dart`

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/config/firebase_bootstrap.dart';
import 'core/config/firebase_emulator_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FirebaseEmulatorConfig.assertAllowed();
  assert(() {
    debugPrint(
      'MMC_CONFIG emulator=${FirebaseEmulatorConfig.enabled} '
      'host=${FirebaseEmulatorConfig.host} '
      'api=${AppConfig.apiBaseUrl}',
    );
    return true;
  }());
  final app = await Firebase.initializeApp(
    options: FirebaseBootstrap.optionsFor(
      useEmulator: FirebaseEmulatorConfig.enabled,
    ),
  );
  await FirebaseEmulatorConfig.configure();
  debugPrint('Firebase initialized: ${app.name}');

  runApp(
    ProviderScope(
      retry: (retryCount, error) => null,
      child: const ArtTasteApp(),
    ),
  );
}
```

The app explicitly selects Emulator or production Firebase options from compile-time configuration. Automatic provider retry is disabled so failed data loads become stable error states rather than endless loading spinners.

### 4.3 Routing and Authentication Redirects

GoRouter redirects unauthenticated users to sign-in, incomplete profiles to onboarding, and profile errors to a dedicated recovery screen. A `ChangeNotifier` refreshes the router when auth, registration, or profile state changes.

**Listing 2. Authentication and onboarding routing**

Source: `app/lib/app/router.dart`

```dart
if (auth.isLoading && !auth.hasValue) {
  return location == '/splash' ? null : '/splash';
}

final user = auth.value;
if (user == null) {
  return isAuthRoute ? null : '/sign-in';
}

if (profile.hasError) {
  return location == '/profile-error' ? null : '/profile-error';
}

if (profile.isLoading) {
  return location == '/splash' ? null : '/splash';
}

final onboardingComplete = profileValue?.onboardingCompleted ?? false;
if (!onboardingComplete) {
  return location == '/onboarding' ? null : '/onboarding';
}
```

This centralization prevents individual screens from implementing inconsistent authentication checks.

### 4.4 State Management

Riverpod providers expose repositories and asynchronous state. The recommendation provider obtains a fresh Firebase ID token through the current Firebase user and calls the API repository.

**Listing 3. Riverpod recommendation provider**

Source: `app/lib/features/recommendations/application/recommendation_providers.dart`

```dart
final recommendationRepositoryProvider = Provider<RecommendationRepository>(
  (ref) => ApiRecommendationRepository(
    tokenProvider: ({bool forceRefresh = false}) async {
      final user = FirebaseAuth.instance.currentUser;
      return user == null
          ? null
          : await user.getIdToken(forceRefresh);
    },
  ),
);

final recommendationFeedProvider = FutureProvider<List<Recommendation>>((
  ref,
) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    throw const RecommendationFailure(
      'Your session is not available. Please sign in again.',
    );
  }
  return ref.watch(recommendationRepositoryProvider).fetchRecommendations();
}, retry: (retryCount, error) => null);
```

When preferences are saved, the preferences screen invalidates the profile and recommendation providers, causing the feed to re-request data.

### 4.5 Authentication Flow

`FirebaseAuthRepository` wraps Firebase Auth. Registration creates the Auth account first; `RegistrationController` then creates the Firestore profile. If profile creation fails, it attempts to delete the Auth account, or at least sign out, and reports the cleanup outcome. This avoids orphaned accounts as far as the client can control.

### 4.6 Onboarding and Preference Persistence

Onboarding has six categories: movements, artwork types, colors, themes, periods, and excluded types. The controller keeps selected IDs in sets and writes them in canonical vocabulary order. This prevents Firestore arrays from depending on user tap order.

**Listing 4. Onboarding persistence**

Source: `app/lib/features/onboarding/application/onboarding_controller.dart`

```dart
await ref
    .read(userProfileRepositoryProvider)
    .completeOnboarding(
      uid: user.uid,
      preferences: UserPreferences(
        movements: _ordered(
          ArtTasteVocabulary.movements,
          state.movements,
        ),
        artworkTypes: _ordered(
          ArtTasteVocabulary.artworkTypes,
          state.artworkTypes,
        ),
        colors: _ordered(ArtTasteVocabulary.colors, state.colors),
        themes: _ordered(ArtTasteVocabulary.themes, state.themes),
        periods: _ordered(ArtTasteVocabulary.periods, state.periods),
        version: ArtTasteVocabulary.preferencesVersion,
      ),
      excludedTypes: _ordered(
        ArtTasteVocabulary.artworkTypes,
        state.excludedTypes,
      ),
    );
```

**Listing 5. Preference update without changing onboarding state**

Source: `app/lib/features/profile/data/user_profile_repository.dart`

```dart
Future<void> updatePreferences({
  required String uid,
  required UserPreferences preferences,
  required List<String> excludedTypes,
}) async {
  try {
    await _firestore.collection('users').doc(uid).update({
      'preferences': preferences.toMap(),
      'excludedTypes': List<String>.from(excludedTypes),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  } catch (error) {
    throw _mapProfileError(error);
  }
}
```

The update intentionally does not modify `onboardingCompleted`, so editing preferences later does not repeat onboarding.

### 4.7 Discover Feed

The feed combines the API recommendation list with the Firestore catalog. The sponsored demo is inserted only as the leading item of For You. Section construction deduplicates IDs and follows a deterministic priority order:

```text
For You → New to ArtTaste → Beyond the Familiar → Explore a Feeling
```

Local pagination reveals six items per section at a time. The catalog is already loaded, so loading more content does not issue another API call. The feed preserves interaction state and scroll position while mounted.

### 4.8 Profile and Collection

The My ArtTaste screen centralizes account actions. It shows the authenticated email, identity card, preference groups, collection counts, Edit My Preferences, and account action. The collection screen uses a Saved/Liked segmented control and the same existing card implementation.

### 4.9 Artwork Images

**Listing 6. Shared image widget with R2 headers and fallback**

Source: `app/lib/features/catalog/presentation/artwork_image.dart`

```dart
const artworkImageUserAgent = 'ArtTaste/1.0 (art discovery app)';
const artworkImageHeaders = <String, String>{
  'User-Agent': artworkImageUserAgent,
};

class ArtworkImage extends StatelessWidget {
  const ArtworkImage({
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.expand = true,
    super.key,
  });

  final String? imageUrl;
  final BoxFit fit;
  final bool expand;
```

The full widget uses `CachedNetworkImage` with `fit: BoxFit.contain`, a loading placeholder, and an error fallback. `BoxFit.contain` protects aspect ratios and avoids arbitrary cropping.

---

## 5. Backend Architecture

### 5.1 Application Structure

```text
services/recommendation/app/
├── main.py
├── api/recommendations.py
├── core/config.py
├── core/firebase.py
├── domain/recommendation.py
├── domain/profile.py
├── domain/scoring.py
└── repositories/
    ├── catalog_repository.py
    ├── interaction_repository.py
    └── profile_repository.py
```

### 5.2 Endpoints

| Method | Path | Purpose |
|---|---|---|
| GET | `/health` | Liveness and environment status |
| GET | `/v1/recommendations?limit=N` | Authenticated recommendations |
| POST | `/v1/recommendations/preview` | Development-only stateless preview; disabled unless configured |

### 5.3 Authentication and Token Verification

The backend uses `HTTPBearer` with automatic errors disabled. A missing or malformed token returns 401. Firebase Admin verifies the ID token with `check_revoked=True`; the UID is taken from the verified token, never from client-supplied profile data. Infrastructure failures return 503 rather than being disguised as bad credentials.

### 5.4 Recommendation Request Lifecycle

1. FastAPI receives `GET /v1/recommendations`.
2. `get_authenticated_uid` validates the bearer token.
3. `FirestoreProfileRepository` reads `users/{uid}`.
4. `FirestoreArtworkCatalog` reads all artwork documents.
5. `FirestoreInteractionRepository` reads disliked artwork IDs.
6. Disliked works are removed from candidates.
7. `recommend()` scores, filters, ranks, and applies artist diversity.
8. FastAPI returns items, scores, matched categories, explanations, candidate count, excluded count, and fallback flag.

**Listing 7. Authenticated recommendation endpoint**

Source: `services/recommendation/app/api/recommendations.py`

```python
@router.get(
    "/recommendations",
    response_model=RecommendationResponse,
    summary="Get authenticated content recommendations",
)
def get_recommendations(
    uid: str = Depends(get_authenticated_uid),
    profile_repository: ProfileRepository = Depends(get_profile_repository),
    catalog: CatalogRepository = Depends(get_firestore_catalog_repository),
    interactions: InteractionRepository = Depends(get_interaction_repository),
    limit: int = Query(default=20, ge=1, le=30),
) -> RecommendationResponse:
    try:
        profile: UserProfile | None = profile_repository.get_profile(uid)
        preferences = profile.preferences if profile is not None else Preferences()
        excluded_types = profile.excluded_types if profile is not None else []

        disliked_ids = interactions.list_disliked_artwork_ids(uid)
        candidates = [
            artwork
            for artwork in catalog.list_artworks()
            if artwork.artwork_id not in disliked_ids
        ]
    except CatalogDataError as exc:
        _unavailable("catalog data validation", exc)
    except DEPENDENCY_FAILURES as exc:
        _unavailable("recommendation data loading", exc)

    return recommend(
        candidates,
        preferences,
        excluded_types=excluded_types,
        limit=limit,
    )
```

### 5.5 Error Handling

The API distinguishes:

- 401 for absent/invalid/revoked authentication;
- 422 for invalid query/request validation;
- 404 for disabled preview;
- 503 for Firebase/catalog dependency failures;
- 500 only for genuinely unexpected failures.

A malformed profile is treated as an empty/cold-start profile rather than crashing recommendations. A malformed artwork document is treated as a catalog data failure because using a partial catalog would hide data problems.

---

## 6. Recommendation System

### 6.1 Preference Representation

The backend receives five lists plus a version:

```text
movements
artworkTypes
colors
themes
periods
```

Artwork metadata is represented by:

```text
artworkId, title, artist, artistId, artworkType,
artMovement, colors, themes, historicalPeriod
```

### 6.2 Actual Weights

**Listing 8. Recommendation weights**

Source: `services/recommendation/app/domain/scoring.py`

```python
@dataclass(frozen=True)
class ScoringWeights:
    """Content weights over the categories the user actually selected."""

    movements: float = 0.32
    artwork_types: float = 0.25
    colors: float = 0.18
    themes: float = 0.15
    periods: float = 0.10
```

The weights sum to 1.0 but the algorithm still explicitly normalizes by the selected categories, so the same weights work when a user selects only one category.

Weights reflect signal strength:

- movement is a strong stylistic signal;
- artwork type is a direct medium preference;
- color and theme are meaningful but more subjective;
- period is a broad contextual signal.

They are a design baseline, not statistically optimized parameters.

### 6.3 Score Formula

For each user-selected category:

```text
score = Σ(w_c × match_c) / Σ(w_c)
```

Only selected categories enter the denominator. Categories with no user selection are inactive.

- Scalar categories (`movements`, `artworkTypes`, `periods`): `match_c` is 0 or 1.
- Multi-value categories (`colors`, `themes`): `match_c` is matched selected values divided by unique selected values.

### 6.4 Critical Metadata Rule

**Listing 9. Missing metadata contributes zero**

Source: `services/recommendation/app/domain/scoring.py`

```python
preferred = _preference_values(preferences, category)
if not preferred:
    return None

available = _artwork_values(artwork, category)
if not available:
    return 0.0, ()

available_set = set(available)
matched = tuple(value for value in preferred if value in available_set)
if category in SCALAR_CATEGORIES:
    score = 1.0 if matched else 0.0
else:
    score = len(matched) / len(set(preferred))
return score, matched
```

This is a deliberate correction of an earlier normalization bug. Previously, missing metadata removed the category from the denominator and could give a type-only work a perfect score. Current behavior penalizes missing metadata by awarding no match, which is the conservative and truthful interpretation.

### 6.5 Candidate and Ranking Logic

1. Deduplicate artwork IDs.
2. Remove excluded artwork types.
3. Remove disliked artworks.
4. Score all remaining works.
5. Rank by descending score; break ties by artist ID, title, artwork ID.
6. Limit each artist to at most two selections in the first pass.
7. If the requested limit is not filled, allow additional positive matches.
8. If still short, add deterministic fallback discovery items.
9. Return explanations built only from actual matched metadata.

### 6.6 Illustrative Example

Preferences:

```text
Artwork type: Painting
Themes: Nature, Landscape
```

A painting matching Landscape but not Nature:

```text
type score:     1.00 × 0.25 = 0.25
theme score:    0.50 × 0.15 = 0.075
active weight:  0.40

score = 0.325 / 0.40 = 0.8125
```

A painting with no theme metadata:

```text
type score:     1.00 × 0.25 = 0.25
theme score:    0.00 × 0.15 = 0
active weight:  0.40

score = 0.25 / 0.40 = 0.625
```

These are illustrative values. In the final live integration check, the actual top item for this preference set was an artwork with `score=0.8125`, matched categories `artworkTypes, themes`, and explanation `Matches type: painting; theme: landscape`.

### 6.7 Discovery and Filtering

- **For You** is ranked personalized output.
- **New to ArtTaste** surfaces non-Met source records.
- **Beyond the Familiar** requires shared metadata while excluding an already-selected movement.
- **Explore a Feeling** requires at least three works for a theme.
- Disliked works are excluded before ranking.
- Excluded types are excluded before scoring.
- The sponsored demo is not part of the API or score.

The system does not learn from likes or saves yet. Those actions are persisted and displayed, but only dislikes explicitly affect the current recommendation request.

---

## 7. Database and Data Management

### 7.1 `users/{uid}`

```json
{
  "uid": "firebaseUid",
  "email": "user@example.com",
  "preferences": {
    "movements": [],
    "artworkTypes": [],
    "colors": [],
    "themes": [],
    "periods": [],
    "version": 1
  },
  "excludedTypes": [],
  "schemaVersion": 1,
  "onboardingCompleted": true,
  "createdAt": "<server timestamp>",
  "updatedAt": "<server timestamp>"
}
```

The profile document ID equals the Auth UID. Preferences store explicit identifiers, not derived scores. `onboardingCompleted` is a one-way client transition from false/missing to true, enforced by rules.

### 7.2 `artworks/{artworkId}`

Important fields include:

```text
artworkId, title, artist, artistId, imageUrl,
sourceImageUrl, sourceType, license, licenseUrl,
attribution, creditLine, sourceUrl, sourceFileId,
sourceMuseum, metadataSource, isPublicDomain,
isSponsored, artworkType, artMovement,
historicalPeriod, colors, themes, description,
creationDate, sourceObjectId, sourceArtistId,
sourceArtistRole, redistributionAllowed,
commercialUseAllowed, shareAlike, imageModified,
schemaVersion, createdAt, updatedAt
```

`imageUrl` is the application delivery URL; `sourceImageUrl` is the original source. Both are retained.

### 7.3 `artists/{artistId}`

```text
artistId, name, biography, imageUrl, website,
artistType, sourceArtistId, schemaVersion,
createdAt, updatedAt
```

### 7.4 `users/{uid}/interactions/{artworkId}`

```text
artworkId, reaction, saved, createdAt, updatedAt
```

`reaction` is `like`, `dislike`, or null. `saved` is independent, allowing a work to be liked and saved simultaneously.

### 7.5 Relationships

- `artworks.artistId` references `artists.artistId`.
- `sourceArtistId` retains the source authority identifier.
- Interaction documents are scoped under the owning user.
- The sponsored artwork is not a Firestore artwork; it is the isolated `DemoSponsoredArtwork` configuration.

### 7.6 Emulator Data

The local Emulator is intentionally seeded with the curated Met data and Commons pilot. Emulator data is exported to `firebase/emulator-data` and is ignored by Git because it contains local Auth state. The production database is not used.

**Listing 10. Firestore interaction transaction**

Source: `app/lib/features/interactions/data/interaction_repository.dart`

```dart
Future<void> setReaction({
  required String uid,
  required String artworkId,
  required InteractionReaction? reaction,
}) {
  final reference = _document(uid, artworkId);
  return _firestore.runTransaction((transaction) async {
    final snapshot = await transaction.get(reference);
    if (!snapshot.exists) {
      transaction.set(reference, {
        'artworkId': artworkId,
        'reaction': reaction?.name,
        'saved': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      transaction.update(reference, {
        'reaction': reaction?.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  });
}
```

The transaction preserves the independent `saved` state when only the reaction changes.

---

## 8. Artwork Sources and Image Delivery

### 8.1 Met Dataset

The curated canonical file contains **120 Met artworks and 29 artists**. Records include source object IDs, source URLs, public-domain/CC0 licensing, credit lines, and provenance fields.

### 8.2 Wikimedia Commons Pilot

The local demonstration includes **12 Commons artworks and 4 associated artists**. Commons records retain:

- source file ID and source file page;
- author/attribution;
- license and license URL;
- share-alike and commercial-use flags;
- source image URL;
- R2 delivery URL.

Commons records are sparse in some metadata fields. The system does not invent missing movement, theme, or period values. This sparsity exposed the recommendation normalization bug and is now handled explicitly.

### 8.3 R2 Separation

R2 stores image objects while Firestore stores structured metadata. This separation allows:

- independent image caching and delivery;
- stable public image URLs;
- replacing delivery storage without changing document schema;
- keeping the source image URL as provenance.

The public R2 development host requires a consistent User-Agent; the app uses the non-sensitive `ArtTaste/1.0 (art discovery app)` value. The exact excerpt is shown in Listing 6.

### 8.4 Image Behavior

- `CachedNetworkImage` provides caching.
- `BoxFit.contain` preserves aspect ratio.
- `expand=false` supports natural-aspect feed images.
- Loading placeholders and error fallbacks are always present.
- Three representative image URLs returned HTTP 200 with `image/jpeg` during the final audit.

---

## 9. ArtTaste Identity

### 9.1 Purpose

The identity is a short, friendly description of the user's **current saved art preferences**. It is explicitly not a personality profile and contains no percentages or unsupported confidence claims.

### 9.2 Classification Approach

The classifier is deterministic and rule-based. It uses the actual preference identifiers and the number of active preference dimensions, not a raw count of selected options across categories with unequal option counts.

**Listing 11. Core ArtTaste Identity rules**

Source: `app/lib/features/profile/domain/art_taste_identity.dart`

```dart
if (totalSelections == 0 || activeCategories == 0) {
  return const ArtTasteIdentity(
    id: 'curious_beginner',
    title: 'The Curious Beginner',
    description:
        'Your ArtTaste is just beginning; a few selections will reveal its direction.',
  );
}

if (activeCategories >= 4) {
  return const ArtTasteIdentity(
    id: 'eclectic_explorer',
    title: 'The Eclectic Explorer',
    description:
        'Your taste spans several movements, subjects and eras; you prefer a collection with range.',
  );
}

if (movements.contains('renaissance') || periods.contains('renaissance')) {
  return const ArtTasteIdentity(
    id: 'renaissance_romantic',
    title: 'The Renaissance Romantic',
    description:
        'You are drawn to Renaissance balance, classical subjects and measured compositions.',
  );
}
```

The full classifier continues with nature/landscape, abstract, focused movement identities, color-led taste, and open-minded default cases. Because it is a pure function, it is tested independently and updates whenever the profile stream emits new preferences.

---

## 10. User Interaction and Personalization

### 10.1 Likes and Saves

Likes and saves are stored in the user's interaction subcollection. They are immediately reflected in the UI and My Collection. They do **not** currently alter recommendation scores. This is distinct from dislikes.

### 10.2 Dislikes

Dislikes are written to the same interaction document with `reaction = dislike`. The FastAPI interaction repository reads all disliked IDs and removes those works before scoring. Dislikes also hide the post locally without resetting the feed.

### 10.3 Collection

The collection screen uses a single implementation with Saved/Liked segmented views. Counts also appear on the profile. Removing a save or like updates the collection through Firestore snapshots.

### 10.4 Preferences

Preferences are explicit selections. My Preferences edits only `preferences`, `excludedTypes`, and `updatedAt`; it does not alter onboarding completion. Saving invalidates the recommendation feed and profile providers.

### 10.5 Distinction Between Signals

| Signal | Stored | Displayed | Affects ranking |
|---|---|---|---|
| Explicit preferences | Firestore profile | Profile/onboarding | Yes |
| Excluded types | Firestore profile | Preferences | Yes |
| Dislike | Interaction document | Hidden post | Yes, removed before scoring |
| Like | Interaction document | Collection | No |
| Save | Interaction document | Collection | No |
| Sponsored demo | Local configuration | For You first item | No |

---

## 11. Security and Development Environment

### 11.1 Authentication

Firebase Authentication owns credentials. The app never stores passwords. The backend verifies Firebase ID tokens using the Admin SDK and extracts the UID from the verified token.

### 11.2 Firestore Rules

Rules restrict profile reads/writes to the owner, validate preference keys and controlled vocabulary values, enforce immutable profile fields, and validate interaction ownership. A profile can transition from incomplete to completed, but not back to incomplete.

### 11.3 Emulator-Only Development

The Flutter app enables Emulator mode only through compile-time flags. The backend requires an explicit Emulator mode plus loopback emulator hosts and the fixed `demo-arttaste` project. Production Firebase is never written during this project's local demonstration.

### 11.4 Configuration

Configuration is supplied through compile-time Dart defines and environment variables. No secrets are stored in the report, source excerpts, or Git. The Emulator export directory is intentionally ignored.

### 11.5 Production Boundary

There is no deployment pipeline, callable production API, production Firebase write, or R2 mutation in this project. The app is a controlled local demonstration.

---

## 12. Testing and Quality Assurance

Detailed evidence is in `docs/FINAL_TEST_REPORT.md`.

| Check | Result |
|---|---|
| Flutter tests | **139 passed**, 0 failed |
| Flutter analyze | No issues |
| Backend tests | **65 passed**, 0 failed |
| Data tests | **135 passed** |
| Firestore rules tests | **43 passed** on isolated port 8081 |
| Debug APK | Built successfully |
| Physical device | Profile, feed, sponsored post, identity, collection visible |
| Live API health | 200 |
| Authenticated recommendation | 200; top match correct |
| Invalid token | 401 |
| Missing token | 401 |
| Dislike exclusion | Passed |
| Image HEAD samples | 3 × 200 image/jpeg |

The default rules command was blocked by the live demo Emulator on port 8080. The same tests passed against an isolated Firestore Emulator on port 8081. This was an environment conflict, not an application failure.

No test failure remains unresolved.

---

## 13. Presentation and Deployment Model

### 13.1 Local Demonstration

The presentation runs on the laptop:

```text
Firebase Auth Emulator     127.0.0.1:9099
Firestore Emulator         127.0.0.1:8080
Emulator UI                127.0.0.1:4000
FastAPI                    127.0.0.1:8000
```

The Xiaomi phone connects by USB. ADB reverse maps the phone's loopback ports to the laptop:

```text
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8080 tcp:8080
adb reverse tcp:8000 tcp:8000
```

The phone is not using the classroom Wi-Fi for application data.

### 13.2 Launcher

`present.cmd` calls `scripts/present.ps1`, which:

- starts Auth/Firestore with `--import` and `--export-on-exit` if needed;
- starts FastAPI with Emulator environment variables;
- waits for ports;
- configures ADB reverse;
- installs the debug APK if present;
- launches the app.

`save-demo.cmd` exports the current Emulator data. Existing Emulator data is preserved.

### 13.3 Deployment Boundary

The current system is deliberately local. A production deployment would require real Firebase projects, a hosted API, production R2 configuration, secrets management, monitoring, and a release APK. None of these are claimed as completed.

---

## 14. Limitations and Future Improvements

### 14.1 Current Limitations

- Recommendation is rule-based, not learned.
- Likes and saves do not currently affect ranking.
- The demo catalog is finite: 132 works in the Emulator.
- Commons metadata is sparse for some fields.
- All 132 image objects were not individually audited; representative images were checked.
- The local app depends on a laptop and USB ADB reverse.
- There is no production deployment, analytics, or evaluation harness.
- Sponsored content is a demo configuration, not a campaign system.

### 14.2 Future Work

- Learn weights from interaction data or add a hybrid collaborative/content model.
- Use likes and saves as ranking feedback after sufficient data exists.
- Expand museum, gallery, and open-access sources.
- Improve artist and gallery discovery pages.
- Add copyright/provenance review workflows.
- Add production hosting, monitoring, and deployment pipelines.
- Add clearly managed sponsored-content campaigns.
- Evaluate recommendation relevance with controlled user studies.

---

## 15. Conclusion

ArtTaste implements a complete local art-discovery pipeline: Flutter UI, Firebase authentication and data, a FastAPI recommendation service, deterministic content-based ranking, discovery-oriented feed sections, interaction persistence, and R2 image delivery.

Its principal technical contribution is an explainable preference-driven recommender that does not treat missing metadata as a perfect match and does not reduce personalization to a rigid filter. The system preserves a discovery gradient while still prioritizing strong explicit preferences.

The current implementation is stable for the planned classroom demonstration when the laptop services, Emulator data, USB connection, ADB reverse mappings, and demo account are preserved. It is not a production deployment, and the report distinguishes implemented behavior from future work.
