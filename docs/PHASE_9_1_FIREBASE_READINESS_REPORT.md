# Phase 9.1 — Production Firebase Readiness Report

**Date:** 5 December 2026  
**Render service:** `https://arttaste-recommendation-trial.onrender.com`  
**Firebase project:** `arttaste-5f8bc`  
**Status:** **Partially verified / blocked before physical testing**

---

## 1. Summary

The Render backend is healthy and rejects unauthenticated recommendation calls. The production Firebase Auth endpoint is reachable.

I could **not** verify production Firestore catalog data, artist documents, document schemas, rules/indexes, or backend catalog reads. The deployed backend does not expose a read-only admin endpoint, and neither a service-account credential nor an approved production test account/token is available to this session.

No production users, documents, rules, indexes, billing, or Render resources were created or modified.

---

## 2. Required Production Collections

The application expects these production collections:

| Collection | Required by | Purpose |
|---|---|---|
| `artworks/{artworkId}` | Flutter catalog, backend | Artwork metadata and recommendation candidates |
| `artists/{artistId}` | Flutter catalog/detail | Artist resolution for detail pages |
| `users/{uid}` | Flutter auth/profile, backend | Preferences, exclusion list, onboarding, profile design |
| `users/{uid}/interactions/{artworkId}` | Flutter interactions, backend | Like/dislike/save state and dislike filtering |
| `sponsored_content` | Optional feed/rules | Active campaign metadata only |
| `interactions` | Legacy compatibility only | Historical top-level interaction records |

The backend reads only `artworks`, `users/{uid}`, and `users/{uid}/interactions`. The app also needs `artists` for detail pages.

---

## 3. Required Fields

### `artworks/{artworkId}`

Required by the Flutter `Artwork` parser:

- `artworkId` — must equal the document ID
- `title`
- `artist`
- `artistId`
- `artworkType`
- `sourceMuseum`
- `sourceUrl`
- `isSponsored`
- `license`
- `isPublicDomain`
- `metadataSource`
- `schemaVersion`

Optional Flutter fields:

- `imageUrl`, `sourceImageUrl`, `sourceType`
- `licenseUrl`, `attribution`, `sourceFileId`
- `redistributionAllowed`, `commercialUseAllowed`, `shareAlike`, `imageModified`
- `description`, `creationDate`
- `artMovement`, `colors`, `themes`, `historicalPeriod`
- `creditLine`, `sourceObjectId`, `sourceArtistId`, `sourceArtistRole`
- `createdAt`, `updatedAt`

Required by the backend `Artwork` model:

- `artworkId`, `title`, `artist`, `artistId`, `artworkType`
- `artMovement`, `colors`, `themes`, `historicalPeriod` are optional

### `artists/{artistId}`

Required by the Flutter `Artist` parser:

- `artistId` — must equal the document ID
- `name`
- `artistType`
- `schemaVersion`

Optional:

- `biography`, `imageUrl`, `website`, `sourceArtistId`
- `createdAt`, `updatedAt`

### `users/{uid}`

Required fields:

- `uid` — must equal the Firebase Auth UID/document ID
- `email`
- `preferences` map:
  - `movements`
  - `artworkTypes`
  - `colors`
  - `themes`
  - `periods`
  - `version`
- `excludedTypes`
- `schemaVersion`
- `onboardingCompleted`

Optional/profile-design fields:

- `profileDesign`
- timestamps accepted by the rules

### `users/{uid}/interactions/{artworkId}`

- Document ID = artwork ID
- `artworkId`
- `reaction` = `like`, `dislike`, or null
- `saved` boolean
- `createdAt`
- `updatedAt`

### `sponsored_content`

Optional for the current demo. The rules expect `status == "active"` for client reads; the seeded production catalog is not required to contain this for the core recommendation path.

---

## 4. Read-Only Checks Performed

### Render

| Check | Result | Fact / limitation |
|---|---|---|
| `GET https://arttaste-recommendation-trial.onrender.com/health` | **200** | Backend reachable; environment reported `production` |
| `GET /openapi.json` | **200** | Route exists; not proof of Firebase data |
| `GET /v1/recommendations` without token | **401** | Auth gate is enforced |
| `GET /v1/recommendations` with invalid token | **401** | Invalid bearer rejected |
| `POST /v1/recommendations/preview` with valid shape | **404** | Preview disabled in production |
| `POST /v1/recommendations/preview` with malformed shape | 422 | Validation occurs before disabled check; no data exposure |

### Firebase Auth

A fake, non-existent account probe returned:

```text
HTTP 400
INVALID_LOGIN_CREDENTIALS
```

This supports:

- Production project `arttaste-5f8bc` is reachable
- The client API key is valid
- Email/password authentication appears enabled

It does **not** prove an existing approved account or Firestore access. No account or data was created.

### Firestore

An unauthenticated Firestore REST request returned **403**.

Verified fact:

- Unauthenticated clients are denied

Not verified:

- Whether production `artworks`/`artists` documents exist
- Whether required fields match the schema
- Whether user/interaction documents exist
- Whether rules/indexes match the repository
- Whether the backend can read the required catalog

---

## 5. Is There a Safe Read-Only Check via Render?

**Not currently.**

The Render deployment exposes:

- `/health` — no Firebase data
- `/v1/recommendations` — requires a valid Firebase ID token
- `/v1/recommendations/preview` — disabled

There is no read-only admin, readiness, or catalog metadata endpoint. The Render service account is configured inside Render, but it is not exposed to this agent and cannot be used to query Firestore directly.

The following are unavailable to this session:

- `FIREBASE_SERVICE_ACCOUNT_JSON`
- `GOOGLE_APPLICATION_CREDENTIALS`
- Firebase CLI/ADC authentication
- An approved production Firebase ID token
- An approved production test account

I did not attempt a guessed login or create a user.

---

## 6. Existing Approved Production Test Account

**Not confirmed.**

- The repository contains no approved production account record.
- The local demo account exists in the emulator only; emulator data is not evidence of production.
- I cannot inspect production Auth users without Admin credentials.
- I did not attempt login with guessed credentials.

An approved existing production account must be confirmed by the owner before a physical read-only test.

---

## 7. Missing Permissions / Configuration

| Missing item | Impact |
|---|---|
| Approved production account or token | Cannot exercise authenticated recommendation/Firestore reads |
| Firebase Admin credential access for this agent | Cannot query Firestore catalog/rules/users directly |
| Confirmation of production catalog presence | App may show an empty feed if catalog is absent |
| Confirmation of production rules/indexes | Profile/interaction reads/writes may fail |
| Production Auth user confirmation | Cannot verify login/detail/profile flow |

The Render service account itself may be configured correctly; that cannot be verified from outside without a read-only endpoint or approved token.

---

## 8. Can Physical Read-Only Testing Begin?

**No, not meaningfully.**

Safe facts currently available:

- Backend is HTTPS-reachable
- Health is OK
- Auth endpoint is reachable
- Unauthenticated recommendations are rejected
- Preview is disabled

Blocked:

- No approved production account is confirmed
- Production catalog presence is unknown
- The app cannot display a verified production feed without catalog data
- Full read-only testing requires login; no credentials were provided or guessed
- The APK was not installed, per instruction

A login-screen launch would not demonstrate Firebase integration or data readiness, so it is not a sufficient readiness test.

---

## 9. Final Status

| Area | Status |
|---|---|
| Render health | **Verified** |
| HTTPS reachability | **Verified** |
| Auth gate behavior | **Verified** |
| Preview disabled | **Verified with valid request** |
| Production Auth API reachable | **Verified via fake credential probe** |
| Production Auth account | **Unverified** |
| Production catalog documents | **Unverified** |
| Production artists documents | **Unverified** |
| Production schema | **Unverified** |
| Production rules/indexes | **Unverified** |
| Backend Firestore read | **Unverified** |
| Physical-device test | **Not performed** |
| Production changes | **None** |

**Overall: partially verified and blocked before physical testing.**

The next required action is user-provided confirmation of an approved production account and an already-ready production catalog/rules state, or an explicitly approved read-only admin method. No production changes should be made to unblock this.

---

## 10. Explicitly Not Done

- No user or test account created
- No Firestore document written, seeded, deleted, or modified
- No rules or indexes deployed/modified
- No billing or Blaze change
- No service-account credential requested, displayed, or stored
- No application code changed
- No APK installed
- No production data used as evidence from the emulator
