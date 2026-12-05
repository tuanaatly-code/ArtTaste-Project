# ArtTaste — Next Development Roadmap

**Document type:** Technical assessment and planning  
**Date:** 3 December 2026  
**Current state:** Working local demonstration; no implementation changes in this phase  
**Status:** Analysis only — no code, configuration, Firebase data, Cloudflare resource, deployment, or billing change was made.

---

## 1. Current Architecture Summary

ArtTaste is a Flutter client backed by Firebase Authentication, Cloud Firestore, a Python/FastAPI recommendation service, and Cloudflare R2 artwork delivery.

```text
Flutter Android app
  ├── Firebase Authentication
  ├── Cloud Firestore
  ├── FastAPI recommendation API
  └── Cloudflare R2 images
```

### Frontend facts verified in the repository

- Flutter 3.50.0 / Dart 3.14.0.
- `app/lib/main.dart` initializes Firebase before `runApp`.
- `app/lib/app/router.dart` uses GoRouter redirects for auth, onboarding, splash, and profile errors.
- Riverpod providers expose Firebase repositories and recommendation state.
- `app/lib/features/recommendations/presentation/recommendation_feed_screen.dart` loads the full Firestore catalog and the recommendation response, then builds four sections locally.
- `app/lib/features/catalog/presentation/artwork_image.dart` uses `CachedNetworkImage` and `BoxFit.contain`.
- The profile screen in `app/lib/features/profile/presentation/profile_screen.dart` shows the identity and collection but has no profile photo, username, public profile, template, or sticker system.
- No existing profile-photo or public-profile implementation was found in the Flutter source.

### Backend facts verified in the repository

- FastAPI application in `services/recommendation/app/main.py`.
- Authenticated endpoint: `GET /v1/recommendations`.
- Health endpoint: `GET /health`.
- Development-only preview endpoint: `POST /v1/recommendations/preview`.
- Firebase ID tokens are verified with Firebase Admin and `check_revoked=True` in `app/core/firebase.py`.
- Firestore profile, catalog, and interaction repositories use the Firebase Admin SDK.
- Recommendation scoring is pure Python in `app/domain/scoring.py`; it does not call an external model or paid API.

### Data and infrastructure facts

- Local demo: 132 artworks, 33 artists, one demo account in the Emulator.
- 120 Met records and 29 Met artists are in the canonical JSON dataset.
- 12 Commons records and 4 associated artists are present in the demo Emulator.
- R2 is used for image delivery through public HTTPS URLs.
- The app currently requires the laptop, local Emulators, FastAPI, USB, and ADB reverse for a complete user journey.

---

## 2. Performance Audit Findings

### 2.1 What was measured

A local CPU benchmark was run with the actual recommendation engine and the 120-record canonical Met JSON:

```text
Environment:      Python 3.11.9, local desktop CPU
Artworks:         120
Iterations:       2,000
Preference set:   Painting + Nature + Landscape
Mean score time:  0.7051 ms per recommendation call
Observed rate:    about 1,418 recommendation calls/second
```

This measures **only the pure scoring/ranking function**. It excludes FastAPI, Pydantic validation, Firebase token verification, Firestore reads, network latency, and Workers/Pyodide overhead. It is not a production latency measurement.

Flutter startup time and live device responsiveness were not benchmarked in this phase because the connected device was unauthorized and the local services were not running. No startup number is claimed.

### 2.2 Findings

#### P1 — Full-resolution image decoding in thumbnail contexts

**Files/functions:**

- `app/lib/features/catalog/presentation/artwork_image.dart` — `ArtworkImage`
- Used by the feed, saved cards, onboarding thumbnails, and catalog screens.

**Current behavior:**

`CachedNetworkImage` is configured with `imageUrl`, `httpHeaders`, `fit`, and width/height. It does not specify `memCacheWidth`, `cacheWidth`, or a decoded target size. Collection thumbnails are displayed at 104 × 128 logical pixels, but the full network image is decoded.

**Why it can be slow:**

- Large artwork files are decoded at their intrinsic resolution.
- Memory pressure and decode work increase during feed scrolling.
- Thumbnail screens pay the same decode cost as full-width artwork posts.
- `BoxFit.contain` protects aspect ratio but does not reduce decoded pixel dimensions.

**Recommended improvement:**

Add optional `cacheWidth`/`memCacheWidth` hints to `ArtworkImage`:

- Feed: roughly screen width × device pixel ratio.
- Collection and onboarding thumbnails: the rendered thumbnail size × device pixel ratio.
- Keep the original URL for quality when the detail screen is opened.
- Preserve `BoxFit.contain`.

**Risk:** Medium-low. Incorrect target sizes can make images soft, especially on high-density screens. Test on the Xiaomi and keep a full-resolution path for detail views.

---

#### P2 — Catalog is fetched repeatedly by client and backend

**Files/functions:**

- `app/lib/features/catalog/application/catalog_providers.dart` — `artworkCatalogProvider`
- `services/recommendation/app/repositories/catalog_repository.py` — `FirestoreArtworkCatalog.list_artworks`
- `services/recommendation/app/api/recommendations.py` — `get_recommendations`

**Current behavior:**

- The Flutter client streams the entire `artworks` collection.
- Every authenticated recommendation request reads the entire artwork collection again in FastAPI.
- The backend has no catalog cache or short-lived result cache.
- The current demo catalog is 132 documents; a production catalog would be larger.

**Why it can be slow or expensive:**

- Duplicate reads on every recommendation refresh.
- Firestore Spark quotas are consumed per document read; 132 reads per API call plus client reads limit the number of sessions.
- Additional latency from repeated network and document mapping.
- Preference saves invalidate recommendations, causing another full catalog read.

**Recommended improvement:**

- Add a short-lived, process-local catalog cache in FastAPI with explicit invalidation.
- Or store the catalog as a versioned JSON/R2 object for the recommendation service.
- Cache recommendation results by `(uid, preferencesVersion, excludedTypes, dislikeRevision)` for a short TTL.
- Keep a lightweight catalog revision/version.

**Risk:** Medium. Cache invalidation errors can show stale art, preferences, or dislikes. Start with a short TTL and a manual/admin invalidation path; do not cache profile data indefinitely.

---

#### P3 — Dislike repository reads all interactions, then filters in Python

**File/function:**

- `services/recommendation/app/repositories/interaction_repository.py` — `list_disliked_artwork_ids`

**Current behavior:**

The repository calls `.get()` on the whole `users/{uid}/interactions` collection and filters `reaction == "dislike"` in Python. A user may have many likes, saves, and skips; all of them are read to find dislikes.

**Why it can be slow:**

- Unnecessary Firestore document reads and payload.
- Grows linearly with interaction history.
- Adds latency to every recommendation request.

**Recommended improvement:**

Use a Firestore query restricted to dislikes:

```text
.where('reaction', '==', 'dislike')
```

The existing fields support this; no schema change is required. Add an index if Firestore requires one for the chosen query.

**Risk:** Low. Verify the query against the Emulator and rules; the existing document shape already supports it.

---

#### P4 — Feed section construction runs on every UI rebuild

**File/function:**

- `app/lib/features/recommendations/presentation/recommendation_feed_screen.dart` — `build`
- `app/lib/features/recommendations/domain/discovery_feed.dart` — `buildDiscoveryFeed`

**Current behavior:**

`buildDiscoveryFeed` is called in the widget build. It rebuilds maps, scans the catalog for New to ArtTaste, scores Beyond the Familiar candidates, groups themes, and sorts results. A like/dislike/save or local page reveal triggers widget rebuilds and can rerun this work.

The catalog is only 132 items today, so the measured impact is likely small. The issue becomes material with a larger catalog.

**Why it can be slow:**

- Repeated O(catalog) work on unrelated UI state changes.
- Sorting and grouping repeated for the same inputs.
- Interaction changes cause full feed rebuilds.

**Recommended improvement:**

Move the pure feed construction into a derived Riverpod provider or a memoized function keyed by catalog, recommendation list, preferences, disliked IDs, and hidden IDs. Keep pagination and expansion in the widget. Add a catalog/recommendation revision to the key.

**Risk:** Medium. Feed ordering and deduplication must remain identical. Add snapshot/order tests before moving the logic.

---

#### P5 — Feed watches several broad providers

**File/function:**

- `recommendation_feed_screen.dart` — `build`
- Providers:
  - `authStateProvider`
  - `recommendationFeedProvider`
  - `artworkCatalogProvider`
  - `userProfileProvider`
  - `dislikedArtworkIdsProvider`

**Current behavior:**

Every provider update rebuilds the whole feed widget. The page also updates `_lastFeed` and `_visibleCounts` during build.

**Why it can cause jank:**

- Broad rebuild scope.
- Any auth/profile emission can trigger feed rebuilding even when unrelated.
- No `select` scoping.

**Recommended improvement:**

- Scope provider watches with `select` where possible.
- Keep feed composition in a derived provider.
- Replace build-time mutation of `_lastFeed`/`_visibleCounts` with explicit state transitions.
- Use keys and smaller section widgets.

**Risk:** Medium-low; UI state regressions and pagination bugs are possible. Regression-test scroll position, dislike hiding, and section order.

---

#### P6 — Profile loads two separate interaction streams

**Files/functions:**

- `app/lib/features/profile/presentation/profile_screen.dart`
- `app/lib/features/interactions/application/interaction_providers.dart`
- `savedInteractionsProvider` and `likedInteractionsProvider`

**Current behavior:**

The profile screen watches both saved and liked providers, causing two Firestore queries and two snapshots when it needs only counts.

**Why it can be slow:**

- Two queries per profile visit.
- Counts can be retrieved more efficiently.
- Profiles with large histories transfer full lists just to show counts.

**Recommended improvement:**

- Add count-only projections or separate count queries.
- Load counts when the profile opens, not full interaction lists.
- Keep full lists for the collection screen.

**Risk:** Low. Count queries must respect rules and remain consistent.

---

#### P7 — Initial startup awaits Firebase and then profile routing

**Files/functions:**

- `app/lib/main.dart`
- `app/lib/core/config/firebase_emulator_config.dart`
- `app/lib/app/router.dart`

**Current behavior:**

The app awaits Firebase initialization and Emulator configuration before `runApp`. The router then uses splash while auth/profile state resolves. No cold/warm startup measurements are available.

**Why it can be slow in production:**

- Firebase initialization and Firestore/Auth handshakes occur before the first meaningful screen.
- The router waits for the profile stream before deciding between onboarding and home.
- Local splash timeouts are 15 seconds; they are upper bounds, not targets.

**Recommended improvement:**

- Measure cold and warm startup on release builds.
- Keep Firebase initialization required, but ensure no unnecessary post-init work blocks the first frame.
- Cache the last validated profile locally only if privacy requirements are satisfied.
- Make the splash/transition state lightweight.

**Risk:** Medium if local profile caching is introduced; private data must be cleared on sign-out and account change. Do not add caching without tests.

---

#### P8 — No measured backend latency or device frame data

**Status:** Not measured in this phase.

The phone was `unauthorized` to ADB and the local services were not running. No launch time, frame time, or API latency result is claimed. The local scoring benchmark is the only measured number.

**Recommended measurement:**

- Release build, physical device, warm and cold start.
- API timing with Emulator and with a deployed backend.
- Image decode/cache behavior in DevTools.
- Feed frame timing during scroll.

---

## 3. Specific Optimization Recommendations

### Priority 0 — Measure before changing

Use a release build and measure:

1. cold start to first frame;
2. sign-in to Discover;
3. time to first image;
4. jank during feed scroll;
5. one recommendation API request latency;
6. Firestore reads per session.

### Priority 1 — Low-risk, high value

1. Add image decode hints for thumbnails and feed images.
2. Change the backend dislike read to a filtered Firestore query.
3. Add a short-lived backend catalog cache and recommendation cache.
4. Measure image cache hit behavior and disk usage.

### Priority 2 — Moderate risk

1. Move feed composition out of `build`.
2. Add provider `select` scoping.
3. Add profile count-only queries.
4. Add catalog/recommendation revision keys.

### Priority 3 — Do not attempt before deployment

1. Major backend architecture rewrite.
2. Complex offline caching.
3. Full recommendation model replacement.
4. Large catalog pagination redesign.

---

## 4. Cloudflare Workers Compatibility Assessment

### 4.1 What Cloudflare does support

Cloudflare’s Python Workers are now a first-class Python environment and officially document **FastAPI support** through an ASGI adapter, including `workers.asgi.entrypoint(app)`. Cloudflare also lists Pydantic as supported. The current FastAPI route model could therefore remain mostly intact at the HTTP layer.

Official references:

- [Python Workers](https://developers.cloudflare.com/workers/languages/python/)
- [FastAPI on Python Workers](https://developers.cloudflare.com/workers/languages/python/packages/fastapi/)
- [Python packages](https://developers.cloudflare.com/workers/languages/python/packages/)
- [Workers limits](https://developers.cloudflare.com/workers/platform/limits/)

Relevant free-tier limits:

```text
CPU time per request:          10 ms
Memory per isolate:            128 MB
Requests per day:              100,000
Worker bundle:                 64 MiB uncompressed
Worker startup time:           1 second
Subrequests per request:       50
```

### 4.2 The blocking dependency: Firebase Admin / Firestore

The current backend depends on:

```text
fastapi
pydantic-settings
firebase-admin
```

`firebase-admin` brings in Firestore through Google libraries that use gRPC and protobuf. The official Firebase Admin Python dependency graph includes `google-cloud-firestore` and `grpcio` ([firebase-admin on PyPI](https://pypi.org/project/firebase-admin/)). Cloudflare Workers is a fetch/HTTP-oriented isolate environment; gRPC is not a supported transport there. The official Firebase Admin Node SDK is explicitly known not to work on Workers because of gRPC, and the Python SDK has the same structural dependency.

This means:

- **FastAPI routing itself:** compatible.
- **Pydantic request/response models:** compatible in the supported Python Workers package environment.
- **Firebase ID token verification through `firebase-admin`:** not compatible as-is.
- **Firestore profile/catalog/interaction repositories:** not compatible as-is.
- **Current endpoint/repository code:** cannot be deployed unchanged.

### 4.3 Required adaptations if Cloudflare Workers is pursued

A Worker-native backend would need:

1. **Auth verification replacement**
   - Verify Firebase ID tokens using Firebase’s public JWKS and a JWT library compatible with Workers.
   - Cache JWKS and enforce audience, issuer, expiry, and revocation policy.
   - This replaces `firebase-admin.auth.verify_id_token`.

2. **Firestore access replacement**
   - Use Firestore REST over `fetch()` (or direct client SDK reads) instead of `google-cloud-firestore` gRPC.
   - Use a service-account OAuth JWT flow or a trusted proxy; never ship service-account secrets to the app.
   - Implement profile, catalog, and dislike reads with REST.
   - This is a repository-layer rewrite, not a route-level change.

3. **ASGI adapter**
   - Expose FastAPI through `workers.asgi.entrypoint(app)`.
   - Remove Uvicorn from the Worker runtime; Workers supplies the server.
   - Move settings to Worker environment variables/secrets.

4. **CPU/memory verification**
   - Benchmark the full request in Python Workers/Pyodide, not only CPython.
   - Test JWT + REST + scoring together against the free 10 ms CPU limit.
   - Verify cold start and 128 MB memory behavior.

### 4.4 CPU suitability estimate

The pure scoring benchmark was **0.7051 ms per call for 120 artworks on local CPython**. This suggests the scoring algorithm itself is a small CPU workload. However:

- Python Workers run through Pyodide/WebAssembly and may be slower.
- JWT verification, JSON parsing, Pydantic validation, and response construction add CPU cost.
- Firestore/network waits do not count toward CPU, but their wall time affects user experience.
- The free 10 ms limit is shared by the full request path.

**Estimate:** scoring is likely feasible, but the complete Firebase-compatible request path is not proven. A small Worker spike is required before any migration decision.

### 4.5 Compatibility conclusion

**Cloudflare Workers is not currently a drop-in replacement for this backend.**

- FastAPI layer: compatible with adaptation.
- Pure recommendation logic: likely compatible.
- Firebase Admin/Firestore: incompatible as-is.
- Required work: significant auth and repository rewrite.
- Recommendation: **do not choose Workers for the four-day delivery unless a short spike proves the REST/JWT path**. Use a conventional free Python web host for the immediate independent-phone milestone.

---

## 5. Free Deployment Alternatives

### 5.1 Render Free Web Service

**Fit with current backend:** highest.

- Python/FastAPI can run as a normal web service.
- Firebase Admin can run in a standard Linux environment with service-account credentials.
- No code rewrite is required for the current FastAPI app.
- Free web services spin down after 15 minutes of inactivity and take about one minute to spin back up ([Render free documentation](https://render.com/docs/free)).
- 750 free instance hours per workspace per month.
- Ephemeral filesystem; the app stores data in Firestore, so this is acceptable.
- Free tier is intended for testing/hobby use, not production.
- A payment method may be requested by an account provider even where a free plan exists; this must be checked during account setup. Do not add billing without explicit approval.

**Best use:** immediate independent-phone backend with minimal code change.

**Caveat:** cold starts of about one minute make the first request after idle poor for a classroom demo. Trigger a warm-up request before the demo.

### 5.2 Cloudflare Workers Free

- Strong zero-cost request allowance (100,000 requests/day).
- No conventional server cold start in the same sense, but Worker startup and Pyodide snapshot behavior still matter.
- 10 ms CPU per request.
- Not compatible with the current Firebase Admin/Firestore path without a rewrite.
- Attractive only after a focused REST/JWT spike.

**Best use:** future edge scoring/API if the repository layer is refactored.

### 5.3 Vercel Hobby / Python Functions

- Python runtime supports ASGI frameworks, so FastAPI is plausible.
- Hobby plan is free, but function limits and cold starts apply.
- Requires adapting the app entry point and dependency bundle.
- Firebase Admin on serverless Python needs a compatibility spike; do not assume gRPC behavior.
- Not the first choice while Render can run the existing app more directly.

### 5.4 Hugging Face Spaces

- Free CPU Spaces can run a Dockerized FastAPI service.
- Sleeps after inactivity; not intended as production.
- Adds another platform and secret-management layer.
- Possible fallback, not preferred for a simple backend.

### 5.5 Options that require billing or are not acceptable

- Firebase Cloud Functions: requires Blaze/pay-as-you-go.
- Google Cloud Run: requires a billing account and card.
- Fly.io / Railway / similar: may require card verification or trial limits.
- Any paid managed backend.

These conflict with the explicit no-billing constraint.

### 5.6 Zero-monthly-cost realism

**A zero-monthly-cost path is realistic for a small demo, but not guaranteed to be production-grade.**

Recommended path:

1. Keep the existing Firebase project on Spark.
2. Deploy the **existing FastAPI** to Render Free or a comparable no-card Python host.
3. Keep R2 as-is.
4. Build the app with the public API URL and production Firebase configuration.
5. Accept cold starts and use a warm-up before a demo.

A genuinely always-on, no-cold-start free backend is not a realistic assumption.

---

## 6. Firebase Spark and R2 Considerations

### 6.1 Firebase Spark

The Spark plan is suitable for a small student app, but it has hard free quotas. The current project must not be upgraded to Blaze.

Relevant quotas to verify in the Firebase console:

- Firestore daily reads/writes/deletes;
- Firestore storage;
- Authentication MAU.

Public pricing references indicate approximately ([Firebase pricing](https://firebase.google.com/pricing)):

```text
Firestore reads:      50,000/day
Firestore writes:     20,000/day
Firestore storage:    1 GiB
Authentication MAU:   50,000
```

These limits must be verified in the current Firebase console before deployment. The exact project plan cannot be confirmed from the repository alone.

### 6.2 Firestore quota implications

The current backend reads the full 132-artwork catalog on every recommendation request. For 50,000 free reads/day:

```text
50,000 / 132 ≈ 378 recommendation requests/day
```

This excludes client catalog reads, profile reads, interactions, auth, and writes. A production-sized catalog or a few active users would exhaust the quota quickly. A backend catalog cache and client-level caching are therefore important before broad use.

### 6.3 R2 current usage

The project uses R2 public image delivery. Existing code references R2 delivery URLs and a stable User-Agent; no secret is present in the Flutter app.

The actual current bucket usage was not available from the repository or this session, so free-tier consumption cannot be confirmed. Cloudflare’s current published free tier is:

```text
Storage:          10 GB-month
Class A ops:      1 million/month
Class B ops:      10 million/month
Egress:           free
```

Source: [R2 pricing](https://developers.cloudflare.com/r2/pricing/).

### 6.4 R2 for future profile photos

Current app/profile code has **no profile photo upload**. The existing R2 bucket is used for artwork delivery, and there is no upload endpoint.

A secure future design:

1. App calls an authenticated backend endpoint.
2. Backend verifies Firebase ID token.
3. Backend generates a short-lived presigned R2 `PUT` URL with a key such as `profiles/{uid}/{uuid}.jpg`.
4. App uploads directly to R2 with the returned URL.
5. Backend stores the verified object URL/path in the user's public profile.
6. Enforce:
   - content type JPEG/PNG/WebP;
   - maximum file size (for example 5 MB);
   - maximum dimensions;
   - authenticated ownership;
   - rate limits;
   - no secret in the app.

Possible alternatives:

- Upload through the backend/Worker and write to R2 server-side.
- A private bucket/prefix with signed read URLs for private photos.
- Public profile photos may use public delivery, but only after explicit publication.

Risks:

- Current bucket may be public and not suitable for private uploads.
- Profile-photo lifecycle and deletion need a retention policy.
- R2 credentials must stay in backend/Worker secrets.
- Existing bucket must not be modified during analysis.

---

## 7. Proposed Architecture for Independent Phone Usage

### 7.1 Target architecture

```text
Android phone on mobile data / Wi-Fi
  ├── Firebase Authentication (production Spark project)
  ├── Cloud Firestore (production Spark project)
  ├── Public HTTPS FastAPI endpoint on a free host
  └── Existing public R2 image URLs
```

No laptop, USB cable, ADB reverse, local Emulator, or local FastAPI would be needed.

### 7.2 Required changes

1. **Production Firebase project on Spark**
   - Auth email/password enabled.
   - Firestore created.
   - Security rules deployed.
   - Catalog imported into production Firestore.
   - No Blaze upgrade, no billing.

2. **Flutter configuration**
   - Add/generate `firebase_options.dart` with the production project's public client configuration.
   - Do not ship server secrets.
   - Remove Emulator flags from the release build.
   - Make `API_BASE_URL` a build-time value pointing to the deployed HTTPS API.
   - Use a separate release/application ID if needed to avoid mixing with the demo.

3. **Backend deployment**
   - Deploy existing FastAPI to Render Free (fastest path) or another no-card host.
   - Add service-account credentials as server-side secrets.
   - Set Firebase project ID and CORS as needed.
   - Add health checks and a warm-up endpoint.
   - Configure daily usage monitoring.

4. **Release APK**
   - Create a release signing key (not in Git).
   - Build a release APK/AAB without Emulator flags.
   - Install on the phone and test on mobile data.
   - Keep the debug demo build separate.

5. **Operations**
   - Monitor Render cold starts and failures.
   - Monitor Firestore Spark usage.
   - Keep the backend stateless; no local file dependence.
   - Have a fallback demo build for the classroom if the free host is cold or unavailable.

### 7.3 What this does not solve

- Free hosting can sleep.
- A free host is not a production SLA.
- Spark quotas are finite.
- Public profile and photo features still need design and security work.
- The classroom demo should still have a local fallback until the deployed path has been rehearsed.

### 7.4 Acceptance criteria for this architecture

- Fresh install on a phone with no laptop connection.
- Register, sign in, complete onboarding.
- Discover feed loads from the deployed API and production Firestore.
- Images load from R2.
- Like/save persists.
- App survives a backend cold start or displays a clear retry state.
- No production secret is present in the APK or repository.
- Firebase remains on Spark; no billing account is attached.

---

## 8. Rare Art / Hidden Gems Proposal

### 8.1 Goal

Create a Discover section that highlights unusual or less-discovered catalog works without making false claims about user discovery percentages.

### 8.2 Honest rarity criteria

Only use measurable catalog data:

- low representation of an artwork's movement in the catalog;
- low representation of its artist;
- non-Met source or independent/Commons origin;
- sparse but valid metadata;
- unusual medium/period combination;
- not already shown in For You or earlier sections.

Do not display:

- “Only 1% of users discovered this”
- popularity claims based on no data
- fabricated discovery counts or achievements.

Permitted labels:

- “Underrepresented in the catalog”
- “Independent source”
- “Less-seen movement”
- “Hidden Gem” only when backed by a catalog metric and an explanation.

### 8.3 Proposed placement

After For You, before New to ArtTaste:

```text
For You
Hidden Gems
New to ArtTaste
Beyond the Familiar
Explore a Feeling
```

This preserves the personalized-first gradient and leaves existing sections intact. Add a new `id: 'hidden_gems'` section and update `used` before constructing subsequent sections.

### 8.4 Relevance gate

A work is eligible only if it has at least one of:

- a selected theme/color/type/period signal;
- a movement not already represented in the user's current selection;
- a non-Met source that matches a selected medium/theme.

Works with no preference connection should not be inserted merely because they are rare.

### 8.5 Proposed selection logic

1. Build frequency maps from the catalog for movement and artist.
2. Compute a deterministic rarity score from inverse frequency and source type.
3. Require a relevance signal from the user's preferences.
4. Exclude disliked, hidden, and already-used works.
5. Sort by relevance first, rarity second, then stable title/ID.
6. Limit to a small number (for example 6).

This is a local section and does not change For You API ranking.

### 8.6 Identity/title achievements

Only add achievements if actual discovery state is persisted. A simple future approach:

- Mark a work as “discovered” only after explicit open/like/save.
- Store achievements in a private user document.
- Show an achievement only when the persisted rule is satisfied.

Do not implement percentage-based social proof in this phase.

### 8.7 Risks

- Duplication with New to ArtTaste/Beyond.
- Sparse metadata can make “rarity” meaningless.
- Rarity scoring can become arbitrary if not documented.
- Extra local computation on every feed rebuild.

**Mitigation:** cache frequency maps once, document the metric, and test ordering/deduplication.

---

## 9. Profile Template and Sticker Proposal

### 9.1 Current state

The profile is a static editorial layout. There are no templates, stickers, featured collections, or user-selected decorations. No schema fields exist for profile customization.

### 9.2 Proposed template system

Start with a small set of fixed templates:

- Minimal Gallery
- Art Journal
- Vintage Museum
- Colorful Scrapbook
- Modern Curator

Each template defines:

- allowed color tokens;
- typography/heading treatment;
- artwork frame shape;
- one or two safe decorative zones;
- a limited set of sticker slots.

### 9.3 Data model proposal

To avoid changing the private profile unnecessarily, use a public profile document later:

```text
publicProfiles/{uid}
  username
  displayName
  templateId
  accentColor
  stickerPlacements: [{ stickerId, slot }]
  featuredArtworkIds: []
  isPublished
  updatedAt
```

The private `users/{uid}` remains private and keeps preferences, exclusions, and saved/liked interactions.

### 9.4 Interaction model

- Choose template from a fixed list.
- Choose from predefined palette tokens.
- Add stickers only to predefined slots/zones.
- Reorder featured artworks from an explicit picker.
- No unrestricted drag-and-drop.
- Default template if none selected.
- Preview before save.

### 9.5 Implementation phases

1. Client-only template renderer on the current profile with local state.
2. Add template selection to the profile UI.
3. Persist to a public profile document after public-profile schema is ready.
4. Add featured artwork selection.
5. Add predefined sticker library and slots.

### 9.6 Risks

- Layout instability on small screens.
- Schema and rules complexity.
- Public/private boundary mistakes.
- Sticker assets and licensing.

**Do not implement free-form canvas editing or arbitrary drag/drop in the four-day window.**

---

## 10. Profile Photo Upload Proposal

### 10.1 Current state

No profile photo field, picker, upload endpoint, or R2 upload path exists. `UserProfile` has no photo/avatar property. Do not duplicate or assume existing functionality.

### 10.2 Recommended flow

```text
Photo picker
  → authenticated request for upload authorization
  → backend verifies Firebase ID token
  → backend validates type/size intent
  → backend returns short-lived presigned R2 PUT URL
  → app uploads directly to R2
  → backend verifies object and stores photo path
  → profile displays signed/public URL
```

### 10.3 Security requirements

- Never embed R2 secret keys in Flutter.
- Verify Firebase ID token on the authorization endpoint.
- Restrict object key to the authenticated UID.
- Enforce content type and maximum size.
- Use random object names; do not trust user-provided keys.
- Rate-limit uploads.
- Strip EXIF metadata if privacy requires it.
- Provide replace/delete behavior.
- Use private bucket/prefix or signed URLs unless the user publishes the photo.

### 10.4 Storage and profile fields

Proposed optional fields only after a migration plan:

```text
photoPath
photoUrl
photoUpdatedAt
```

or a `publicProfiles/{uid}` field for the public view. Do not store binary image data in Firestore.

### 10.5 Risks

- R2 CORS and presigned URL configuration.
- Public bucket exposure.
- Image abuse and storage growth.
- Profile privacy.
- Android image-picker permissions.

**Postpone until the public profile and R2 upload path are separately approved.**

---

## 11. Public Profile and Username Search Proposal

### 11.1 Current state

`users/{uid}` contains private email, preferences, exclusions, and onboarding state. There is no username, public profile, or search screen. Saved/liked interactions are private subcollections.

### 11.2 Proposed data model

```text
publicProfiles/{uid}
  uid
  username
  usernameLower
  displayName
  photoUrl
  templateId
  accentColor
  stickerPlacements
  featuredArtworkIds
  isPublished
  updatedAt

usernames/{usernameLower}
  uid
```

- `publicProfiles` is readable only when `isPublished == true`.
- `usernames` supports uniqueness and prefix search.
- Private `users` and interactions remain owner-only.
- Featured artwork IDs are explicit and public; saved artworks are never automatically public.

### 11.3 Username rules

- 3–20 characters;
- lowercase letters, digits, underscore;
- reserved names (admin, arttaste, support);
- uniqueness enforced in a transaction;
- change with a migration/redirect policy if needed.

### 11.4 Search

Use a prefix query on `usernameLower` (for example `>= query`, `< query + \uf8ff`) with a limit and debounce. Do not load all users to the client.

### 11.5 Privacy

- Public fields only.
- Email never public.
- Preferences only if the user explicitly chooses to publish them.
- Saved/liked lists private.
- Featured works explicitly selected.
- No follower/friend/social feed features.
- Provide an unpublish/delete action.

### 11.6 Risks

- Firestore rules are difficult to get right.
- Username enumeration and abuse.
- Data migration/backfill.
- Search index and rule tests.
- Public photo moderation.

**Postpone username search and public profiles; they are the highest security complexity in this roadmap.**

---

## 12. Privacy and Security Considerations

1. **Keep R2 secrets server-side.** No `R2_ACCESS_KEY`, `R2_SECRET_KEY`, or service-account JSON in Flutter or Git.
2. **Keep Firebase service-account credentials out of the app.**
3. **Verify ID tokens server-side.**
4. **Enforce Firestore owner rules** for private profiles and interactions.
5. **Separate public profile data from private account data.**
6. **Validate uploads** by MIME type, extension, magic bytes, size, and dimensions.
7. **Use signed, short-lived upload URLs.**
8. **Never trust `uid` from request bodies**; derive it from the verified token.
9. **Rate-limit** uploads, search, and recommendation endpoints.
10. **No fake popularity or discovery statistics.**
11. **Keep the existing demo account and Emulator data untouched.**
12. **Do not deploy or attach billing during planning.**

---

## 13. Four-Day Prioritized Implementation Plan

The plan assumes one developer and preserves a working demo at all times.

### Essential MVP

1. Preserve current app and demo.
2. Low-risk performance fixes:
   - image decode sizing;
   - dislike query optimization;
   - backend catalog/recommendation caching.
3. Independent-phone path:
   - production Firebase Spark project;
   - Render Free (or equivalent) FastAPI deployment;
   - release APK with public API/Firebase configuration;
   - test on the phone without USB.
4. Warm-up and retry UX for cold starts.
5. Regression tests and a fallback local demo.

### Important but optional

1. Rare Art / Hidden Gems as a local Discover section.
2. Profile template selection with client-side templates.
3. Launcher icon and visual-token refinement.

### Postpone

1. Profile photo upload.
2. Public profiles.
3. Username search.
4. Sticker library.
5. Freeform profile customization.
6. Cloudflare Workers migration.
7. Full design-system rewrite.

### Day-by-day

#### Day 1 — Performance and deployment spike

- Measure release startup and feed performance.
- Add only low-risk image decode hints and backend query/caching improvements.
- Create a Render Free service and deploy the existing FastAPI in a staging configuration.
- Test the API with a throwaway Spark test user; no production data migration yet.
- Acceptance: API reachable over HTTPS; recommendation response works; no billing.

#### Day 2 — Independent phone build

- Configure production Firebase Spark project and security rules.
- Import/seed the catalog into production Firestore with an explicit, audited import.
- Build a release APK with production Firebase config and public API URL.
- Test registration/login/feed on mobile data.
- Set up warm-up and error handling for Render cold starts.
- Acceptance: complete journey on phone without laptop/USB.

#### Day 3 — Rare Art and profile template

- Add Rare Art as a local deterministic section, with tests.
- Add client-side template selection and a default template renderer.
- Keep For You API/scoring unchanged.
- Acceptance: no duplicate sections, no ranking regression, identity/preferences still correct.

#### Day 4 — Stabilize and demonstrate

- Add launcher icon/assets if time.
- Full Flutter/backend tests and analyze.
- Build release/debug APKs.
- Rehearse: warm backend, sign in, feed, rare section, profile, collection.
- Keep local demo fallback.
- Do not start photo/public profile work unless all prior acceptance criteria are met.

### If deployment slips

Do not sacrifice the working local demo. Deliver the performance improvements, Rare Art, and templates only after the demo is preserved. The independent-phone goal is the highest-risk item and must be validated early.

---

## 14. Risks, Dependencies, and Acceptance Criteria

| Phase | Dependency | Main risk | Acceptance |
|---|---|---|---|
| Performance | Release measurement | Optimizing unmeasured paths | Measurable improvement, no visual regression |
| Render deployment | Free account, service account secret | Cold start/availability | HTTPS API works after warm-up |
| Production Firebase | Spark project, rules, data import | Quota/security | Auth + feed on phone, rules tests |
| Release APK | Signing key/config | Signing/build mismatch | Install and use without laptop |
| Rare Art | Catalog metadata | Irrelevant or duplicate works | Relevant, deduped, tested section |
| Templates | UI/assets | Layout instability | Fixed templates fit all screens |
| Photo upload | R2 presign/backend | Secret exposure/misuse | Auth + type/size validation, private by default |
| Public profiles | New schema/rules | Privacy leak | Only opted-in public fields visible |
| Username search | Index/rules | Enumeration/abuse | Prefix search, rate limit, no private data |
| Icon/design | Asset/licensing | Unverified assets | Original icon and tested adaptive variants |

### What can be implemented without changing the current architecture?

- Image decode sizing.
- Firestore dislike query optimization.
- Backend caching.
- Rare Art local section.
- Client-only profile templates.
- Launcher icon.
- Some provider/rebuild optimizations.

### What requires backend changes?

- Recommendation/catalog caching.
- Photo upload authorization.
- Public profile write/read policies if server-mediated.
- Any Worker/REST replacement of Firebase Admin.

### What requires deployment?

- Independent phone usage.
- Production Firebase configuration.
- Public API and release APK.
- Any real profile photo upload or public profile.

### What could introduce regressions?

- Recommendation/caching changes.
- Firestore rules changes.
- Public/private profile separation.
- Feed composition/provider refactoring.
- Image decode hints (quality).
- Release configuration vs debug demo.

### What should not be attempted within four days?

- Full Cloudflare Workers migration.
- Freeform profile canvas.
- Follower/following or social features.
- Public profiles + username search + photo upload all at once.
- Production-scale redesign of the catalog.
- Any paid hosting, Blaze upgrade, or billing setup.

---

## Final Decision

**Do not start with Cloudflare Workers.** The current FastAPI layer is supported there, but Firebase Admin/Firestore is not a drop-in fit and would require a significant auth/repository rewrite. For the four-day window, the realistic zero-monthly-cost path is a conventional free Python host such as Render Free, using the existing FastAPI and Firebase Spark.

**Recommended first implementation phase:** performance instrumentation and the independent-phone deployment spike, in that order. Rare Art and profile templates are worthwhile only after the phone can run without the laptop. Profile photo upload, public profiles, username search, and Workers migration should be postponed until the core independent deployment is stable.
