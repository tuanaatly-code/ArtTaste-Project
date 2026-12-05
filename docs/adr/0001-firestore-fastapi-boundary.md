# ADR 0001 — Firestore for ordinary data, FastAPI for recommendations

## Status

Accepted.

## Context

ArtTaste needs authentication, user profiles, artwork metadata, interactions, saved items, and personalized recommendations. Firebase Authentication and Cloud Firestore are required by the specification. A Python recommendation service is also required.

## Decision

- Flutter talks directly to Firebase Authentication and Cloud Firestore for ordinary reads and writes.
- Flutter calls a FastAPI service only for personalized recommendations and taste summaries.
- The FastAPI service verifies Firebase ID tokens and uses the Firebase Admin SDK.
- Recommendation results are computed on request, not stored in Firestore.

## Consequences

### Positive

- Fewer network hops for simple operations.
- Firestore security rules protect user-owned data.
- Recommendation logic is centralized, testable, and cannot be tampered with by the client.
- Service-account credentials never enter the mobile app.

### Negative

- Two data-access paths must be documented and secured.
- The app depends on the API for personalized content.
- Firestore rules and API authorization must both be tested.

## Alternatives considered

- **All traffic through FastAPI:** More secure in one place, but adds latency and unnecessary code for simple CRUD.
- **All logic in Flutter:** Duplicates scoring logic, exposes recommendation weights, and cannot safely use Admin SDK credentials.
- **Cloud Functions:** Adds a second backend runtime without a clear MVP benefit.
