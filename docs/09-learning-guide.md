# Learning Guide — How ArtTaste Works

This guide explains the system in the terms you would use in a project presentation or viva. It describes the intended design; Phase 0 only implements the foundation.

## 1. The big picture

ArtTaste has three main parts:

1. **Flutter app** — what the user sees and taps.
2. **Firebase** — identity and stored data.
3. **FastAPI recommendation service** — the personalization logic.

A simple way to explain it:

> The app handles the user interface and ordinary reads/writes. Firebase handles login and storage. The Python service answers one difficult question: “Given this user's taste profile, which artworks should be shown next?”

## 2. Why use both Firestore and FastAPI?

Firestore is a document database. It is good at:

- storing a user profile,
- storing artwork metadata,
- storing a like or save,
- reading a list of saved artworks.

It is not the right place for recommendation logic because:

- the logic must be consistent for every user,
- it needs configurable weights,
- it must be testable without a UI,
- it needs server credentials that must never be shipped in the app.

FastAPI is a small Python web service. It receives an authenticated request, reads the necessary data, calculates scores, and returns ranked artwork IDs.

## 3. Authentication and the ID token

When a user logs in, Firebase Authentication creates a session. The Flutter SDK stores and refreshes the session. The app can ask Firebase for an **ID token**, which is a signed proof of the user's identity.

The app sends that token to FastAPI:

```http
Authorization: Bearer <firebase-id-token>
```

FastAPI uses the Firebase Admin SDK to verify the signature and expiry. If the token is valid, the service trusts the user ID inside it. If not, it returns `401`.

Do not confuse:

- **Firebase client configuration** — identifies the Firebase project; it is not a service-account secret.
- **Service-account credentials** — allow full admin access; they stay on the server.

## 4. Firestore in one minute

Firestore stores data as documents inside collections:

```text
users/{uid}
artworks/{artworkId}
users/{uid}/interactions/{artworkId}
```

A document is similar to a JSON object. Collections are similar to tables, but documents can have nested maps and arrays.

Security rules run on Google's servers. They decide whether a request is allowed. For example:

```text
A user may read only their own user document.
A user may write only their own interactions.
Catalog data is read-only for clients.
```

The client cannot be trusted to enforce these rules, so they must be written and tested separately.

## 5. The recommendation algorithm

The first version is **content-based filtering**. It does not learn from other users. It compares artwork metadata with the user's preferences.

For each artwork, the service calculates five match scores:

- movement match,
- artwork type match,
- theme match,
- color match,
- period match.

Each score is between 0 and 1. The final score is a weighted average:

```text
score =
  0.30 × movement
+ 0.25 × type
+ 0.20 × theme
+ 0.15 × color
+ 0.10 × period
```

If a dimension is missing, it is omitted and the remaining weights are renormalized. This avoids punishing an artwork just because a museum record lacks a field.

### Where the preferences come from

Onboarding selections set the starting affinity:

- selected tag → `1.0`
- unselected tag → `0.0`

Interactions adjust the affinity:

- like → `+2` points
- save → `+4` points
- dislike → `-3` points
- skip → `0`

The points are scaled before being added, so one save does not permanently dominate the profile. The exact scale and cap are configuration values and must be tested.

### Why the result changes

Suppose a user likes several Impressionist paintings with nature themes.

1. The like events are stored in Firestore.
2. The next recommendation request loads those events.
3. The affinity for “Impressionism” and “nature” increases.
4. Artworks with those tags score higher.
5. The feed order changes.

This is the core personalization loop. It is simple, but it is real.

## 6. Diversity and exploration

A pure “highest score” list would repeatedly show the same artists. The service therefore:

- limits how many works by one artist appear in a page,
- reserves part of the page for artists the user has not interacted with,
- reserves a small part for broader exploration,
- always removes excluded artwork types, even during exploration.

The initial targets are 60% preference, 25% discovery, and 15% exploration. These are experiment values, not laws of nature. If there are not enough candidates, the service fills from the remaining ranked pool.

## 7. Why not machine learning?

The dataset is small and structured. A weighted scorer is:

- explainable,
- deterministic,
- easy to unit test,
- cheap to run,
- easy to change without retraining.

A neural network would need much more data, add infrastructure, and make it harder to explain why an artwork appeared. The specification explicitly asks for a transparent first version.

## 8. What “testable” means here

The recommendation logic is written as pure Python functions:

```text
input: user profile + interactions + artwork list + config
output: ranked artwork IDs + scores + reasons
```

Because the functions do not call Firestore or HTTP, tests can use small fixture datasets and assert exact behavior. For example:

- an excluded type never appears,
- a liked movement increases the score,
- one artist cannot fill the whole page,
- missing metadata does not crash the scorer,
- the same input produces the same ranking.

## 9. How to explain the architecture in one answer

> ArtTaste uses Flutter for a single Android/iOS codebase. Firebase Authentication manages identity, and Firestore stores user profiles, artwork metadata, and interaction events. A FastAPI service verifies Firebase ID tokens and runs a transparent weighted content-based recommender. The app writes explicit preferences and interactions; the server derives affinity scores and returns ranked artwork IDs. This keeps the scoring consistent, testable, and independent of the client.

## 10. Glossary

| Term | Meaning |
|---|---|
| **ID token** | Signed proof of the logged-in Firebase user |
| **Firestore rule** | Server-side access control for a document path |
| **Affinity** | A 0–1 score showing how much a user likes a tag |
| **Content-based filtering** | Recommending items by comparing item attributes to user preferences |
| **Cold start** | The situation where a new user has little or no interaction data |
| **Diversity** | Avoiding a feed dominated by one artist or style |
| **Idempotent** | Repeating the same write does not create a duplicate effect |
| **Service account** | Server credential with admin access; never ship it in the app |
