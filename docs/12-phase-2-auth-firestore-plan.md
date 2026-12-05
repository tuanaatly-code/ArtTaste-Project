# Phase 2 — Firebase Auth + Firestore Integration Plan (Revised)

**Status: proposal for approval. No application code changes and no dataset import have been performed.**

## 1. Confirmed decisions

- Firestore database: existing **`eur3` (Europe multi-region)** database in the ArtTaste Firebase project. Do not create another database or change its location.
- Authentication: Email/Password is enabled.
- Interaction model: **one document per user-artwork pair**.
- Dataset limitation: keep Cubism, Surrealism, Abstract Art, and Contemporary Art in onboarding, but never fabricate matches. Handle sparse coverage gracefully. Do not add another artwork source before the MVP.
- Configuration: Firebase client configuration stays separate from administrative credentials.
- Security: Firebase Authentication + Firestore rules; FastAPI verifies Firebase ID tokens.
- Testing: Firebase Emulator Suite must validate rules before deployment.
- Import: no production import until implementation review and approval.

## 2. Current project state

### Flutter

- `main.dart` starts `ProviderScope` and `ArtTasteApp`.
- `go_router` has one route: the Phase 0 foundation screen.
- Firebase packages are declared but not initialized.
- No auth, profile, artwork, artist, or interaction models exist yet.
- No `firebase_options.dart`, `google-services.json`, or
  `GoogleService-Info.plist` is present.
- Android application ID and iOS bundle ID are `com.arttaste.arttaste`.

### FastAPI

- Only `GET /health` is implemented.
- `firebase-admin` is declared as a dependency.
- No token verification or Firestore access exists yet.

### Dataset

- 120 artworks, 29 canonical artists.
- 120 public-domain CC0 records.
- All image URLs checked and decoded.
- No Cubism, Surrealism, Abstract Art, or Contemporary Art records.
- JSON records do not contain Firestore `createdAt`.

## 3. Revised interaction schema

Collection:

```text
interactions/{uid}_{artworkId}
```

Fields:

| Field | Type | Notes |
|---|---|---|
| `userId` | string | Required for rules and queries; equals the document ID prefix |
| `artworkId` | string | Required for rules and relationships |
| `feedback` | string or null | `like`, `dislike`, or `null` |
| `isSaved` | boolean | Independent of feedback |
| `isViewed` | boolean | Set when the user opens the artwork detail |
| `updatedAt` | timestamp | Server timestamp on every write |

### Why `userId` and `artworkId` fields are added

The requested user-facing fields are `feedback`, `isSaved`, `isViewed`, and
`updatedAt`. Firestore rules cannot split a document ID into `{uid}` and
`{artworkId}`. Without `userId` and `artworkId` fields, the rules cannot prove
that:

- the document belongs to the authenticated user,
- the document ID is exactly `{uid}_{artworkId}`,
- a user did not create a duplicate interaction under a different ID.

They are small metadata fields, not user-facing content.

### Behavior

- `feedback` is a single field, so like and dislike cannot coexist.
- `isSaved` is independent, so a user can like and save the same artwork.
- `isViewed` is set when the detail screen opens. It is not written on every
  scroll impression.
- A dislike may clear `isSaved` in the same update as a product choice.
- Upserting the same pair updates the existing document; repeated taps cannot
  create a second interaction.
- Queries:
  - Saved: `where('userId', '==', uid).where('isSaved', '==', true).orderBy('updatedAt', descending)`.
  - Recent: `where('userId', '==', uid).orderBy('updatedAt', descending)`.
  - Viewed/recommendation history: `where('userId', '==', uid).where('isViewed', '==', true)`.

## 4. Final Firestore schema

### `users/{uid}`

| Field | Type |
|---|---|
| `uid` | string; must equal the document ID |
| `email` | string; must equal `request.auth.token.email` |
| `preferences` | map |
| `preferences.movements` | empty array<string> at creation |
| `preferences.artworkTypes` | empty array<string> at creation |
| `preferences.colors` | empty array<string> at creation |
| `preferences.themes` | empty array<string> at creation |
| `preferences.periods` | empty array<string> at creation |
| `preferences.version` | integer (`1`) |
| `excludedTypes` | empty array<string> at creation |
| `schemaVersion` | integer (`1`) |
| `onboardingCompleted` | boolean; `false` at creation |
| `createdAt` | timestamp |
| `updatedAt` | timestamp |

`preferences` stores explicit onboarding selections, not derived scores.
Profiles created before `onboardingCompleted` existed are treated as incomplete.

### `artworks/{artworkId}`

| Field | Type | Null? |
|---|---|---|
| `artworkId` | string | no |
| `title` | string | no |
| `artist` | string | no |
| `artistId` | string | no |
| `imageUrl` | string | no |
| `description` | string | yes |
| `creationDate` | string | yes |
| `artMovement` | string | yes |
| `artworkType` | string | no |
| `colors` | array<string> | no |
| `themes` | array<string> | no |
| `historicalPeriod` | string | yes |
| `sourceMuseum` | string | no |
| `sourceUrl` | string | no |
| `isSponsored` | boolean | no |
| `createdAt` | timestamp | no; added by import |
| `updatedAt` | timestamp | no; added by import |
| `creditLine` | string | yes |
| `license` | string (`CC0`) | no |
| `isPublicDomain` | boolean | no |
| `sourceObjectId` | string | no |
| `sourceArtistId` | string (Object API constituent ID) | no for current dataset |
| `sourceArtistRole` | string (`Artist`, `Maker`, `Former Attribution`) | no for current dataset |
| `metadataSource` | string | no |
| `schemaVersion` | integer | no; added by import |

### `artists/{artistId}`

| Field | Type | Null? |
|---|---|---|
| `artistId` | string | no |
| `name` | string | no |
| `biography` | string | yes |
| `imageUrl` | string | yes |
| `website` | string | yes |
| `artistType` | string | no |
| `sourceArtistId` | string (Object API constituent ID) | yes |
| `schemaVersion` | integer | no; added by import |
| `createdAt` | timestamp | no; added by import |
| `updatedAt` | timestamp | no; added by import |

### `sponsored_content/{campaignId}`

| Field | Type |
|---|---|
| `artworkId` | string |
| `artistId` | string |
| `status` | `active` or `paused` |
| `targetTags` | array<string> |
| `createdAt` | timestamp |
| `campaignName` | string |

No sponsored records are imported in Phase 2.

## 5. Schema audit against the actual dataset

| Finding | Resolution |
|---|---|
| All 120 artwork records lack `createdAt` | Add a server timestamp during import. |
| Dataset uses `license: "CC0"`; old doc example says `Public Domain` | Standardize on `CC0` and update the data-model document. |
| `artworkId` exists as a field and as the document ID | Keep both equal. |
| `sourceObjectId`, `sourceArtistId`, `sourceArtistRole`, `metadataSource` exist | Document as provenance fields; source IDs come from the Met Object API. |
| Rembrandt appears as two display-name artist records with source ID `162297` | Merge under `artist_rembrandt`; final artist count is 29. |
| Artist IDs are name-derived slugs, with `sourceArtistId` preserved | Document this; do not derive slug from source ID. |
| `artists` documents contain `artistId` and `sourceArtistId` | Add both to the data-model document. |
| 120 descriptions are null | Allowed; UI uses a metadata fallback. |
| 45 artworks have null movement | Allowed; no guessing. |
| No modern movement coverage | Keep onboarding options; use fallback ranking and disclosure. |
| No `sponsored_content` records | Keep collection empty for now. |

## 6. Security rules proposal

Proposed changes from the current draft:

1. Require `users.email == request.auth.token.email`.
2. Validate the profile field set and `preferences` shape.
3. Require `updatedAt == request.time` on every profile update.
4. Keep `email` and `createdAt` immutable.
5. Catalog collections remain read-only for authenticated clients.
6. Interactions use the new user-artwork document model.
7. Sponsored content remains active-only and read-only.
8. Test every allow/deny case in the emulator before deploying.

Draft:

```text
rules_version = '2';

service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() {
      return request.auth != null;
    }

    function isOwner(uid) {
      return signedIn() && request.auth.uid == uid;
    }

    function validFeedback(feedback) {
      return feedback == null
        || feedback == 'like'
        || feedback == 'dislike';
    }

    function validPreferenceShape(preferences) {
      return preferences is map
        && preferences.keys().hasOnly([
          'movements', 'artworkTypes', 'colors', 'themes', 'periods', 'version'
        ])
        && preferences.movements is list
        && preferences.artworkTypes is list
        && preferences.colors is list
        && preferences.themes is list
        && preferences.periods is list
        && preferences.version == 1;
    }

    function emptyPreferences(preferences) {
      return validPreferenceShape(preferences)
        && preferences.movements.size() == 0
        && preferences.artworkTypes.size() == 0
        && preferences.colors.size() == 0
        && preferences.themes.size() == 0
        && preferences.periods.size() == 0;
    }

    match /users/{uid} {
      allow read: if isOwner(uid);

      allow create: if isOwner(uid)
        && request.resource.data.keys().hasOnly([
          'uid', 'email', 'preferences', 'excludedTypes',
          'schemaVersion', 'onboardingCompleted', 'createdAt', 'updatedAt'
        ])
        && request.resource.data.uid == uid
        && request.resource.data.email is string
        && request.resource.data.email == request.auth.token.email
        && emptyPreferences(request.resource.data.preferences)
        && request.resource.data.excludedTypes is list
        && request.resource.data.excludedTypes.size() == 0
        && request.resource.data.schemaVersion == 1
        && request.resource.data.onboardingCompleted == false
        && request.resource.data.createdAt == request.time
        && request.resource.data.updatedAt == request.time;

      allow update: if isOwner(uid)
        && request.resource.data.diff(resource.data).affectedKeys()
          .hasOnly([
            'preferences', 'excludedTypes', 'onboardingCompleted', 'updatedAt'
          ])
        && request.resource.data.uid == resource.data.uid
        && request.resource.data.email == resource.data.email
        && request.resource.data.schemaVersion == resource.data.schemaVersion
        && request.resource.data.createdAt == resource.data.createdAt
        && validPreferenceShape(request.resource.data.preferences)
        && request.resource.data.excludedTypes is list
        && (
          !request.resource.data.diff(resource.data).affectedKeys()
            .hasAny(['onboardingCompleted'])
          || (
            request.resource.data.get('onboardingCompleted', false) == true
            && resource.data.get('onboardingCompleted', false) == false
          )
        )
        && request.resource.data.updatedAt == request.time;

      allow delete: if false;
    }

    match /artworks/{artworkId} {
      allow read: if signedIn();
      allow write: if false;
    }

    match /artists/{artistId} {
      allow read: if signedIn();
      allow write: if false;
    }

    match /sponsored_content/{campaignId} {
      allow read: if signedIn() && resource.data.status == 'active';
      allow write: if false;
    }

    match /interactions/{interactionId} {
      allow read: if signedIn()
        && resource.data.userId == request.auth.uid;

      allow create: if signedIn()
        && request.resource.data.keys().hasOnly([
          'userId', 'artworkId', 'feedback', 'isSaved', 'isViewed', 'updatedAt'
        ])
        && request.resource.data.userId == request.auth.uid
        && request.resource.data.artworkId is string
        && interactionId == request.auth.uid + '_' + request.resource.data.artworkId
        && validFeedback(request.resource.data.feedback)
        && request.resource.data.isSaved is bool
        && request.resource.data.isViewed is bool
        && request.resource.data.updatedAt == request.time;

      allow update: if signedIn()
        && resource.data.userId == request.auth.uid
        && request.resource.data.diff(resource.data).affectedKeys()
          .hasOnly(['feedback', 'isSaved', 'isViewed', 'updatedAt'])
        && request.resource.data.userId == resource.data.userId
        && request.resource.data.artworkId == resource.data.artworkId
        && interactionId == request.auth.uid + '_' + resource.data.artworkId
        && validFeedback(request.resource.data.feedback)
        && request.resource.data.isSaved is bool
        && request.resource.data.isViewed is bool
        && request.resource.data.updatedAt == request.time;

      allow delete: if signedIn()
        && resource.data.userId == request.auth.uid;
    }
  }
}
```

`validFeedback` is a helper so the null/like/dislike check is grouped
unambiguously. The exact rules syntax and all allow/deny cases must be tested in
the Firebase Emulator Suite.

## 7. Index changes

Replace the old `action`/`timestamp` indexes with:

- `interactions`: `userId ASC`, `isSaved ASC`, `updatedAt DESC` (Saved).
- `interactions`: `userId ASC`, `updatedAt DESC` (recent).
- `interactions`: `userId ASC`, `isViewed ASC` (viewed history).
- `artworks`: `artMovement ASC`, `title ASC`.
- `artworks`: `artworkType ASC`, `title ASC`.
- `artworks`: `historicalPeriod ASC`, `title ASC`.
- `sponsored_content`: `status ASC`, `createdAt DESC`.

The recommendation service loads the catalog through the Admin SDK and filters
in Python; it does not rely on these client indexes.

## 8. Import and duplicate prevention

### Catalog import order

1. Validate 120/29 again.
2. Import `artists` first.
3. Import `artworks`.
4. Verify 29 artists and 120 artworks.
5. Verify `artworks.artistId` joins to an artist.
6. Import only to the emulator first.

### Duplicate prevention

- Deterministic IDs:
  - `artworks/{artworkId}`
  - `artists/{artistId}`
- No `collection.add()`.
- Upsert with `set(..., merge=True)` or an idempotent transaction.
- Preserve `createdAt` for existing documents; set it only on first creation.
- Add `schemaVersion: 1` and `updatedAt` during import.
- Reject duplicate artwork/artist IDs before writing.
- Batch size at most 400.
- Do not import `users`, `interactions`, or `sponsored_content`.
- Use a service account outside the repository, or Application Default
  Credentials on Cloud Run.

The existing `seed_firestore.py` needs updating for timestamps, schema version,
duplicate checks, artist validation, final file paths, and production/emulator
mode separation.

## 9. Implementation order and files

No code changes start until approval.

### Step 1 — Firebase initialization in Flutter

| File | Action | Purpose |
|---|---|---|
| `app/lib/firebase_options.dart` | Create locally (generated; ignore in Git) | Platform Firebase client options |
| `app/lib/main.dart` | Modify | `WidgetsFlutterBinding.ensureInitialized()`, `Firebase.initializeApp`, then `runApp` |
| `app/lib/core/firebase/firebase_bootstrap.dart` | Create (optional) | Keep initialization/testable logic out of `main.dart` |
| `.gitignore` | Modify | Ignore `app/lib/firebase_options.dart`, `firebase/.firebaserc`, platform config |
| `app/android/app/google-services.json` | Local only | Android client config; never commit |
| `app/ios/Runner/GoogleService-Info.plist` | Local only | iOS client config; add to Xcode target; never commit |
| `app/android/app/build.gradle.kts`, `app/android/settings.gradle.kts` | Review/modify only if FlutterFire requires the Google Services plugin | Android Firebase wiring |
| `app/ios/Runner.xcodeproj/project.pbxproj` | Review local Xcode changes | Add plist reference if required; verify bundle ID |

Exit test: app launches with the real Firebase project and no initialization
exception; existing widget test still passes.

### Step 2 — Email/password authentication

| File | Action | Purpose |
|---|---|---|
| `app/lib/features/auth/data/auth_repository.dart` | Create | Wrap `FirebaseAuth` sign-in/register/sign-out |
| `app/lib/features/auth/application/auth_providers.dart` | Create | `authStateChanges`, controller, loading/error state |
| `app/lib/features/auth/presentation/sign_in_screen.dart` | Create | Email/password login UI |
| `app/lib/features/auth/presentation/sign_up_screen.dart` | Create | Registration UI |
| `app/lib/core/errors/auth_error_mapper.dart` | Create | Map `FirebaseAuthException.code` to readable errors |
| `app/lib/app/router.dart` | Modify | Add auth routes and redirects |
| `app/lib/app/app.dart` | Modify | Consume router/provider state if needed |
| `app/lib/features/home/presentation/home_screen.dart` | Create | Temporary authenticated home with sign-out/status |
| `app/test/features/auth/auth_error_mapper_test.dart` | Create | Error mapping tests |
| `app/test/features/auth/sign_in_screen_test.dart` | Create | Basic widget states |

Exit test: register, sign out, sign in, and persistent session work against the
Auth emulator; invalid credentials show a readable error.

### Step 3 — User profile creation and retrieval

| File | Action | Purpose |
|---|---|---|
| `app/lib/data/models/user_profile.dart` | Create | Typed profile + preferences |
| `app/lib/data/repositories/user_repository.dart` | Create | Create/read/watch `users/{uid}` |
| `app/lib/features/profile/application/user_profile_providers.dart` | Create | Profile stream tied to auth state |
| `app/lib/features/auth/data/auth_repository.dart` | Modify | Create profile only on first registration |
| `app/lib/app/router.dart` | Modify | Redirect based on profile/onboarding state |
| `app/test/data/user_profile_test.dart` | Create | Model/from-map/to-map tests |
| `app/test/features/profile/user_repository_test.dart` | Create | Repository tests with the emulator |

Exit test: first registration creates one user document; subsequent sign-ins do
not duplicate it; another user cannot read it.

### Step 4 — Typed artwork and artist models/repositories

| File | Action | Purpose |
|---|---|---|
| `app/lib/data/models/artwork.dart` | Create | Artwork document model, nullable fields |
| `app/lib/data/models/artist.dart` | Create | Artist document model |
| `app/lib/data/repositories/artwork_repository.dart` | Create | Read catalog and Explore queries |
| `app/lib/data/repositories/artist_repository.dart` | Create | Read artist documents |
| `app/lib/data/providers/catalog_providers.dart` | Create | Riverpod providers for models/queries |
| `app/test/data/artwork_model_test.dart` | Create | Timestamp/null/array parsing |
| `app/test/data/artist_model_test.dart` | Create | Artist parsing |

Exit test: all 120 artworks and 29 artists parse; no field is fabricated; null
movement/description remain null.

### Step 5 — Interaction writes and updates

| File | Action | Purpose |
|---|---|---|
| `app/lib/data/models/interaction.dart` | Create | User-artwork state model |
| `app/lib/data/repositories/interaction_repository.dart` | Create | Upsert feedback/save/viewed state |
| `app/lib/features/interactions/application/interaction_providers.dart` | Create | State and transaction orchestration |
| `app/test/data/interaction_model_test.dart` | Create | Feedback/save/viewed mapping |
| `app/test/features/interactions/interaction_repository_test.dart` | Create | Like/save/view/dislike sequencing |

Exit test: same document ID on every update; like + save coexist; like → dislike
updates one document; saved queries work; `isViewed` is set on detail open.

### Step 6 — Firebase Emulator tests

| File | Action | Purpose |
|---|---|---|
| `firebase/firestore.rules` | Modify | New user-artwork interaction model and stricter profile rules |
| `firebase/firestore.indexes.json` | Modify | New interaction indexes |
| `firebase/tests/firestore.rules.test.js` | Create | Rules allow/deny tests |
| `package.json` | Modify | Add `@firebase/rules-unit-testing` and test script |
| `scripts/test-rules.cmd` | Create | Reproducible rules test wrapper |
| `data/scripts/seed_firestore.py` | Modify | Emulator import with timestamps, schemaVersion, duplicate checks |
| `firebase/README.md` | Modify | Emulator/test/import instructions |

Exit test: rules tests pass; emulator contains 29 artists/120 artworks; one user
cannot read another user's profile or interactions; catalog writes are denied.

### Step 7 — FastAPI ID-token verification

| File | Action | Purpose |
|---|---|---|
| `services/recommendation/app/core/security.py` | Create | Verify Bearer Firebase ID token |
| `services/recommendation/app/api/deps.py` | Create | FastAPI auth dependency |
| `services/recommendation/app/main.py` | Modify | Wire dependency/protected route |
| `services/recommendation/tests/test_auth.py` | Create | Missing/invalid/valid token cases |

Use Application Default Credentials or a service account outside the repo.
Do not put Admin credentials in Flutter or Git.

Exit test: request without a token returns 401; invalid token returns 401; valid
emulator token returns the expected UID. Recommendation endpoints remain
unimplemented until the next phase.

### Step 8 — Production import (only after approval)

- Deploy rules and indexes only after emulator tests pass.
- Import to `eur3` with the Admin SDK and a service account outside Git.
- Verify 29/120 counts and relationships.
- No app or dataset changes during this step.

## 10. Manual Firebase Console actions

1. **Do not create another Firestore database.** The existing `eur3` database
   is the target. Do not attempt to change its location.
2. Confirm Email/Password authentication remains enabled.
3. Add an Android app:
   - package `com.arttaste.arttaste`,
   - download `google-services.json`,
   - keep it local and uncommitted.
4. Add an iOS app:
   - bundle ID `com.arttaste.arttaste`,
   - download `GoogleService-Info.plist`,
   - add it to the Xcode Runner target,
   - keep it local and uncommitted.
5. Run `npx firebase login` and `npx firebase use <project-id>` locally.
   Keep `.firebaserc` out of Git.
6. Generate a service-account key for the FastAPI/import phase.
   Store it outside the repository and never share it.
7. Do **not** deploy security rules and do **not** import the dataset yet.
   Those steps wait for implementation review and emulator tests.

No manual collection creation is needed; Firestore creates collections on first
write.

## 11. Movement coverage behavior

Because the 120-work catalog has no Cubism, Surrealism, Abstract Art, or
Contemporary Art:

- Keep those movements in onboarding.
- A selected movement with no catalog match contributes no match; do not
  substitute a different movement as if it matched.
- The recommendation service should use other selected dimensions and the
  exploration bucket to return useful works.
- The API should expose `fallbackUsed` (or a coverage warning) so the UI can
  explain limited coverage.
- If exclusions remove every candidate, show an empty state with a link to edit
  preferences. Do not show fabricated results.
- The UI may show a small “limited catalog” note for those movements.

## 12. Approval gates

1. Approve this revised schema and rules shape.
2. Complete the Console app registration and local FlutterFire configuration.
3. Implement Steps 1–5 in small increments with tests.
4. Run emulator rules/catalog tests.
5. Get explicit approval before deploying rules or importing to `eur3`.
6. Add FastAPI token verification before exposing recommendation endpoints.
