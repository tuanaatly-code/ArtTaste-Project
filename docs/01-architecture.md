# ArtTaste Architecture

This document explains the system at a level you can defend in a project presentation. It describes the intended design; Phase 0 implements only the foundation.

## 1. Architectural style

ArtTaste uses a **thin-client, server-assisted** architecture:

- The Flutter app owns presentation and user interaction.
- Firebase Authentication owns identity and sessions.
- Cloud Firestore owns ordinary application data.
- A small FastAPI service owns personalized recommendation logic.

The split is deliberate. Most operations are simple document reads and writes, which Firestore handles well from the client. Recommendation scoring needs cross-user logic, configurable weights, and the Firebase Admin SDK, so it belongs on a server.

```text
┌─────────────────────────────────────────────────────┐
│ Flutter app (Android + iOS)                         │
│                                                     │
│  Auth gate ──► Onboarding gate ──► Five-tab shell   │
│                                      │              │
│  Home ──► recommendation API        │              │
│  Explore ──► Firestore queries      │              │
│  Detail ──► Firestore + interactions│              │
│  My Taste ──► recommendation API    │              │
│  Saved ──► interactions query       │              │
│  Profile ──► Firestore + Auth       │              │
└───────────────┬─────────────────────┬───────────────┘
                │                     │
                │ Firebase SDK        │ HTTPS + ID token
                ▼                     ▼
┌───────────────────────┐   ┌─────────────────────────┐
│ Firebase              │   │ FastAPI                 │
│                       │   │                         │
│ Authentication        │   │ Verify Firebase ID token│
│ Cloud Firestore       │◄──│ Read profile + catalog  │
│                       │   │ Score and rank          │
│ users                 │   │ Return IDs + reasons    │
│ artworks              │   │                         │
│ artists               │   │ Firebase Admin SDK only │
│ interactions          │   │ on the server           │
│ sponsored_content     │   └─────────────────────────┘
└───────────────────────┘
```

## 2. Component responsibilities

### Flutter application

- Renders the five main sections: Home, Explore, My Art Taste, Saved, Profile.
- Maintains authentication state and redirects unauthenticated users.
- Collects onboarding preferences and writes them to the user document.
- Reads artwork, artist, and sponsored metadata from Firestore.
- Sends authenticated requests to FastAPI for recommendations and taste summaries.
- Records interactions with deterministic document IDs so repeated taps are idempotent.
- Handles loading, empty, error, and missing-image states.
- Uses the same code on Android and iOS; platform-specific code is avoided unless there is a strong reason.

Recommended Flutter libraries:

| Library | Purpose |
|---|---|
| `flutter_riverpod` | Dependency injection and async state |
| `go_router` | Auth/onboarding redirects and tab shell |
| `firebase_core` | Firebase initialization |
| `firebase_auth` | Registration, login, logout, session |
| `cloud_firestore` | User, artwork, interaction data |
| `http` | Recommendation API calls |
| `cached_network_image` | Image caching and fallback |
| `intl` | Date formatting |

No code generation is required for the MVP. Models are small, hand-written immutable classes with `fromMap` and `toMap`.

### FastAPI recommendation service

- Verifies the Firebase ID token on every personalized request.
- Reads the authenticated user's profile and interactions.
- Loads the artwork catalog through a small in-memory cache with a TTL.
- Applies exclusions before scoring.
- Runs pure Python scoring, diversity, and quota logic.
- Returns artwork IDs, scores, optional reasons, and taste summary data.
- Never exposes Firebase service-account credentials to the client.

The Phase 5.2 content preview is a deliberate temporary exception: it is
stateless, unauthenticated, accepts explicit preferences, and reads the
canonical JSON catalog server-side. The authenticated personalized flow above
remains the production target.

The service is stateless. It can be restarted without losing user data because Firestore is the source of truth.

### Firebase

- **Authentication:** email/password for the MVP; persistent sessions are handled by the SDK.
- **Firestore:** users, artworks, artists, interactions, sponsored content.
- **Security rules:** enforce ownership and read-only catalog data.
- **Emulators:** local development without touching production data.

Firebase Admin SDK is used only by the recommendation service and seed scripts.

## 3. Why not alternative designs

### Why not let Flutter compute recommendations?

It would duplicate scoring logic in Dart and Python, make behavior harder to test, and allow a modified client to inflate its own profile. The server also needs the Firebase Admin SDK, which must never ship in the app.

### Why not use Cloud Functions?

Cloud Functions would add a second backend runtime, another deployment target, and another language/configuration surface. FastAPI is already required by the specification and is easier to test as a pure Python service.

### Why not use a vector database or ML model?

The catalog starts at 120 artworks with structured metadata. A weighted content-based scorer is transparent, fast, testable, and explainable. A vector database would add infrastructure without improving the MVP.

### Why not store recommendation results?

Recommendations depend on the latest preferences and interactions. Computing them on request avoids stale results. At 120–300 artworks, the computation is trivial.

## 4. End-to-end data flows

### Registration and onboarding

1. User registers with Firebase Authentication.
2. App creates `users/{uid}` with `displayName`, `email`, `createdAt`, `onboardingCompleted = false`, empty `preferences`, and empty `excludedTypes`.
3. Onboarding writes selected movement, type, color, theme, and period tags.
4. App sets `onboardingCompleted = true`.
5. Router redirects to Home.

### Personalized feed

1. App calls `GET /v1/recommendations?limit=20` with the Firebase ID token.
2. FastAPI verifies the token and loads the user document, catalog, and interactions.
3. Engine excludes unwanted types and disliked artworks.
4. Engine scores remaining candidates and applies artist diversity.
5. API returns ranked artwork IDs, scores, and explanations.
6. App joins the IDs against its Firestore catalog and renders cards.
7. A dislike invalidates the feed request so the work is not immediately shown again.

### Interaction loop

1. User likes, dislikes, saves, or skips an artwork.
2. App writes an interaction document with a deterministic ID.
3. Next recommendation request reads the new interaction.
4. Affinity scores change; ranking changes.
5. My Art Taste reflects the updated profile.

### Saved artworks

Saved items are not a separate collection. The app queries
`users/{uid}/interactions` where `saved == true`, then resolves each artwork ID
against the catalog. This avoids duplicate state and keeps unsave independent of
like/dislike.

### Authenticated recommendations and interactions (Phase 5.3)

1. Flutter sends the Firebase ID token to `GET /v1/recommendations`.
2. FastAPI verifies the token and derives the UID only from the verified token.
3. FastAPI loads `users/{uid}`, the Firestore artwork catalog, and
   `users/{uid}/interactions`.
4. Disliked artwork IDs are removed before the pure content scorer runs.
5. Flutter joins returned IDs against its catalog and renders explanations.
6. Like, dislike, and save write one owner-scoped interaction document keyed by
   artwork ID. Rules require the owner, an existing artwork, validated state,
   and server timestamps.
7. A successful dislike invalidates the recommendation feed so the disliked work
   is not immediately shown again.

The unauthenticated content preview is disabled by default and is rejected in
production aliases. Local Emulator mode is also explicit and development/test
only: the backend requires `demo-arttaste`, loopback Auth/Firestore hosts, and
anonymous Admin credentials; Flutter requires the `USE_FIREBASE_EMULATOR` Dart
define, initializes a dedicated `demo-arttaste` Firebase configuration, and
never enables Emulator mode in release builds.

## 5. Cross-platform strategy

The project is created with both `android` and `ios` platform folders. Android is the primary local target because the development machine runs Windows. iOS compatibility is maintained by:

- choosing libraries that support both platforms,
- avoiding Android-only widgets and platform channels,
- keeping business logic in shared Dart code,
- keeping Firebase configuration for both platforms,
- testing the iOS build on macOS when a Mac is available.

A Windows machine cannot compile or sign an iOS app. The iOS folder and Dart code can still be developed and reviewed. See [iOS notes](05-ios-notes.md).

## 6. Configuration and secrets

- Flutter reads the API base URL from `--dart-define=API_BASE_URL=...`.
- The Firebase client configuration is not a service-account secret, but generated config files are excluded from git by default to avoid environment mixing.
- The FastAPI service uses Application Default Credentials on Cloud Run, or `GOOGLE_APPLICATION_CREDENTIALS` locally.
- Firestore service-account JSON files are ignored by git.
- No service-account key is ever placed in the Flutter application.

## 7. Testing strategy

| Layer | Tests |
|---|---|
| Recommendation domain | Pure unit tests for scoring, normalization, exclusions, quotas, diversity, and taste archetypes |
| FastAPI | Health, authentication rejection, request validation, response contract |
| Firestore rules | Emulator tests for owner access and read-only catalog data |
| Flutter models/repositories | Unit tests with fake data sources |
| Flutter widgets | Onboarding, feed card actions, empty/error states |
| End-to-end | Sign up, onboard, browse, react, restart, saved, taste, sponsored |

The recommendation engine is tested without Firebase or HTTP. This is the most important test layer because it contains the product's differentiating logic.

## 8. Deployment view

```text
Android/iOS app
      │
      ├── Firebase project (Auth + Firestore)
      │
      └── Cloud Run service (FastAPI container)
              │
              └── same Firebase project via Admin SDK
```

For local development:

- Flutter runs on an Android emulator/device.
- Firebase emulators run Auth and Firestore.
- FastAPI runs with `uvicorn`.
- The app reaches the host API differently depending on the target:
  - Android emulator: `http://10.0.2.2:8000`
  - iOS simulator (macOS): `http://127.0.0.1:8000`
  - Physical Android over USB: `http://127.0.0.1:8000` through
    `adb reverse tcp:8000 tcp:8000`; Auth and Firestore reverse ports 9099 and
    8080 similarly
  - Physical device over LAN: `http://<host-LAN-IP>:8000`

The API base URL must be configurable, never hard-coded.

## 8. Phase 5.4 discovery architecture (planned)

**Status: design only.** The current implementation remains the Phase 5.3
single-feed flow. No Phase 5.4 feed, ranked discovery, or ingestion code has
been implemented.

### 8.1 Current feed constraint

`RecommendationFeedScreen` currently owns the entire feed: loading state,
recommendation request, catalog join, error state, and one card layout. This is
adequate for the current demo but should not absorb four more discovery
sections.

### 8.2 Proposed feed composition

```text
DiscoveryFeedScreen
  ├── FeedSectionController / providers
  ├── ForYouSection              (existing recommendations)
  ├── BeyondTheFamiliarSection   (future)
  ├── EmergingVoicesSection      (future)
  └── ExploreAFeelingSection     (future)
```

Each section should be independently loadable and renderable through a shared
contract:

- section ID, title, dek/subtitle;
- layout kind: editorial feature, horizontal rail, grid, paired composition;
- items with artwork plus optional discovery context/explanation;
- explicit loading, empty, and error policy;
- no requirement that a section be populated.

Reusable presentation pieces should include a section header, editorial artwork
feature, artwork rail, compact discovery card, and an artwork action row. The
screen should remain one vertical scroll; horizontal artwork rails are allowed
inside sections, but horizontal navigation must not conflict with vertical
scrolling. A separate Quick Discovery swipe mode is deferred.

Artwork cards open artwork detail. Like, dislike, save, and “Why this artwork?”
remain available. “Why this artwork?” must use the existing explanation data
and must not fabricate a reason.

### 8.3 Recommendation boundary

The current content scorer remains the production ranking path for the
deadline. The planned two-stage architecture is:

1. **Candidate generation**: similar works, works by liked/saved artists,
   style/theme/visual neighbours, recent works, emerging collections, and
   unfamiliar taste-adjacent works.
2. **Ranking**: taste similarity, artist diversity, novelty, exploration
   potential, feedback, metadata confidence, and recency where relevant.

Candidate generation and ranking are separate services/concepts. The
recommendation engine must not depend on source-specific museum APIs. New
signal weights require documented experiments, deterministic tests, and review
before production changes.

### 8.4 Ingestion boundary

The public recommendation/catalog model must not absorb every source-specific
field. The proposed flow is:

```text
Museum API / open dataset / artist submission / curator addition
        │
        ▼
Source adapter → normalize → validate rights/license → moderation
        │
        ├── pending/rejected: not public
        └── verified: publish canonical artwork/artist records
```

Canonical published records keep stable IDs, source attribution, source URL,
license, and provenance. `verificationStatus`, submission state, and moderation
notes belong primarily to the ingestion/moderation layer. Generic `tags` should
not be added until the taxonomy is reviewed. Artist-submitted images must not be
assumed reusable.

The existing 120 artworks and 29 artists must remain unchanged by this design
until migration is separately approved.
