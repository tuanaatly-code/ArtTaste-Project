# Recommendation API Contract

Status: **Phase 5.3 authenticated content recommendations implemented.**

Base URL is environment-specific and supplied to Flutter with `--dart-define=API_BASE_URL=...`.

## Phase 5.2 content preview

`POST /v1/recommendations/preview` is a stateless development-only endpoint. It
does not require authentication and does not read Firebase. It accepts explicit
preferences and reads the canonical JSON catalog server-side. It is disabled by
default; set `ARTTASTE_ENABLE_PREVIEW=true` only for local development/tests.
Production configuration rejects enabling it.

See [Content Recommendation Engine](14-content-recommendation.md) for the
scoring formula, weights, normalization, diversity, and fallback rules.

## Authentication

`GET /v1/recommendations` requires a Firebase ID token:

```http
Authorization: Bearer <firebase-id-token>
```

The service verifies the token with the Firebase Admin SDK and derives the UID
exclusively from the verified token. A missing, expired, revoked, or invalid
token returns `401`. Missing backend Firebase configuration returns `503`.

## `GET /health`

Public liveness endpoint.

```json
{
  "status": "ok",
  "service": "arttaste-recommendation",
  "environment": "development"
}
```

## `GET /v1/recommendations`

Returns ranked, diversified artwork identifiers for the authenticated user.

### Request

- `limit`: query integer, 1–30, default 20.
- No UID is accepted in the request. Identity comes only from the token.

### Response

```json
{
  "items": [
    {
      "artworkId": "met_436535",
      "score": 0.87,
      "matchedCategories": ["movements", "themes"],
      "explanation": "Matches movement: post_impressionism; theme: nature",
      "fallback": false
    }
  ],
  "candidateCount": 120,
  "excludedCount": 0,
  "fallbackUsed": false,
  "generatedAt": "2026-11-18T18:00:00Z"
}
```

The client resolves artwork metadata from its catalog by ID.

### Behavior

1. Verify the bearer token and derive `uid`.
2. Load `users/{uid}` preferences and `excludedTypes`.
3. Load the Firestore artwork catalog.
4. Load `users/{uid}/interactions` and remove disliked artwork IDs.
5. Pass the remaining candidates and profile to the pure scoring engine.
6. Apply content scoring, artist diversity, and fallback.
7. Return ranked IDs, scores, matched categories, and explanations.

Missing or malformed profiles are treated as cold-start preferences; they do not
crash the request. Missing Firebase configuration or catalog access fails
closed rather than falling back to the unauthenticated preview.

## `GET /v1/taste-profile`

Planned for a later phase. It is not implemented in Phase 5.3.

## Error shape

```json
{
  "detail": "Human-readable error message"
}
```

Expected status codes:

| Code | Meaning |
|---|---|
| `400` | Malformed request |
| `401` | Missing or invalid Firebase ID token |
| `403` | Authenticated but not allowed |
| `404` | Resource not found |
| `422` | Validation error |
| `503` | Firebase or catalog temporarily unavailable |

## Configuration

Recommendation weights, artist diversity, and fallback behavior are server-side
configuration and are not controlled by the client.

- `ARTTASTE_FIREBASE_PROJECT_ID`: required for authenticated recommendations.
- `GOOGLE_APPLICATION_CREDENTIALS`: local backend-only Firebase Admin
  credentials outside Git; Cloud Run uses its attached service account.
- `ARTTASTE_ENABLE_PREVIEW`: defaults to `false`; set `true` only for
  development/tests. Production configuration rejects enabling it.
- `ARTTASTE_FIREBASE_EMULATOR_MODE`: development/test only. Requires
  `ARTTASTE_FIREBASE_PROJECT_ID=demo-arttaste` and explicit loopback
  `ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST` and
  `ARTTASTE_FIRESTORE_EMULATOR_HOST` values.
- Production aliases `production` and `prod` reject both preview and Emulator
  mode.
