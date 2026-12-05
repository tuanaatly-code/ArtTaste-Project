# ArtTaste Phase 2 — Safe Performance Improvements and Render Free Trial

**Date:** 3 December 2026  
**Scope:** Performance improvements, remote configuration preparation, Render Free deployment trial  
**Final classification:** **Blocked for independent-phone deployment; local demo preserved**  
**No deployment, billing activation, Firebase production write, R2 change, or commit was performed.**

---

## 1. Summary

Part A was implemented and tested:

- Bounded image decode widths for thumbnail and feed contexts.
- Short-lived backend catalog cache.
- Filtered Firestore dislike query.
- Configurable recommendation timeout for remote cold starts.
- Remote build configuration and a separate Render blueprint.
- Firebase Admin support for a service-account JSON supplied through an environment variable.

Part B was prepared but could **not be deployed**:

- No Render account/API access was available.
- No production Firebase service-account JSON was present.
- Production Firestore data/credentials could not be verified or created under the session rules.
- No public API URL or release APK could therefore be produced or tested.

The local demo configuration and data were not modified.

---

## 2. Performance Improvements

### 2.1 Artwork image decoding

**Files changed:**

- `app/lib/features/catalog/presentation/artwork_image.dart`
- `app/lib/features/catalog/presentation/catalog_screen.dart`
- `app/lib/features/interactions/presentation/saved_screen.dart`
- `app/lib/features/onboarding/presentation/onboarding_screen.dart`
- `app/lib/features/recommendations/presentation/recommendation_feed_screen.dart`

**Change:**

`ArtworkImage` now accepts an optional `memCacheWidth`. When supplied, `CachedNetworkImage` decodes the in-memory image at that width while retaining the original URL and disk-cache behavior.

Applied widths:

- Feed: screen width × device pixel ratio.
- Saved/catalog list thumbnails: 104 logical px × device pixel ratio.
- Onboarding thumbnails: 104 logical px × device pixel ratio.
- Detail screen: no forced width, preserving full detail quality.

**Why:**

The audit found that 104 × 128 thumbnail slots decoded full-resolution artwork images. This reduces decode memory/work in lists and onboarding while preserving aspect ratio and R2 loading.

**Risk/limitation:**

No physical-device before/after frame or memory measurement was available because the device was unauthorized. The implementation is therefore verified by widget tests and code inspection, not by a measured device benchmark.

**Regression check:**

- R2 User-Agent header test passed.
- `BoxFit.contain`/aspect-ratio test passed.
- New `memCacheWidth` test passed.
- Full Flutter suite passed.

---

### 2.2 Backend catalog caching

**Files changed:**

- `services/recommendation/app/repositories/catalog_repository.py`
- `services/recommendation/app/api/recommendations.py`
- `services/recommendation/tests/test_repositories.py`

**Change:**

Added `CachedCatalogRepository`, a thread-safe process-local wrapper with a **30-second TTL**. A singleton is created per backend process and wraps `FirestoreArtworkCatalog`.

- A cache hit returns a copy of the cached list.
- A cache miss reads Firestore.
- Expiry refreshes the cache.
- `invalidate()` is available for explicit invalidation.
- Backend restart naturally clears the cache.
- No Redis or paid service.

**Why:**

Every recommendation request previously read the entire Firestore `artworks` collection. The client also reads the catalog. A 30-second cache reduces repeated backend reads while limiting staleness for a static catalog.

**Risk/limitation:**

Catalog changes are visible after at most 30 seconds. This is documented and acceptable for the current static demo catalog; it would need explicit invalidation for a frequently changing production catalog.

**Test:**

`test_catalog_cache_reuses_reads_until_ttl_then_invalidates` verifies one delegate call within TTL, a second after expiry, and a third after explicit invalidation.

---

### 2.3 Dislike query

**Files changed:**

- `services/recommendation/app/repositories/interaction_repository.py`
- `services/recommendation/tests/test_repositories.py`

**Change:**

The Firestore interaction repository now queries only documents with `reaction == "dislike"`:

```python
.where("reaction", "==", "dislike")
```

Previously it read every like, save, skip, and dislike and filtered in Python.

**Semantics preserved:**

- Only disliked IDs are returned.
- Likes and saves are not excluded.
- No schema migration.
- Single-field equality does not require a composite index.
- Existing owner-only interaction rules remain applicable.

**Test:**

The repository tests use a fake query-capable Firestore client and confirm only `met_1` is returned when `met_2` is liked and `met_3` is saved without a dislike.

---

### 2.4 Cold-start network timeout configuration

**Files changed:**

- `app/lib/core/config/app_config.dart`
- `app/lib/features/recommendations/data/recommendation_repository.dart`

**Change:**

Recommendation requests now use a compile-time timeout:

```text
RECOMMENDATION_TIMEOUT_SECONDS
default: 20 seconds
remote build: 90 seconds
```

The existing error state and Retry action remain. No keep-alive requests or polling were added.

**Why:**

Render Free may take about one minute to wake from idle. A 20-second timeout would make the first request fail unnecessarily. The remote build helper sets 90 seconds.

**Limitation:**

A longer client timeout cannot fix a Render outage; it only tolerates a cold start. The app must still show a retry path.

---

### 2.5 Deferred optimizations

The following audit findings were **not implemented** because their regression risk outweighed the immediate benefit:

- Moving `buildDiscoveryFeed` out of the widget build.
- Count-only profile queries.
- Broad provider `select` refactoring.
- Feed provider restructuring.

The current catalog is small (132 works), and these changes could alter section ordering, pagination, or interaction behavior. They remain future work.

---

## 3. Performance Verification

### Flutter

```text
flutter test
140 passed
0 failed
```

The previous count was 139; the new image `memCacheWidth` test adds one passing test.

```text
flutter analyze
No issues found
```

### Backend

```text
pytest services/recommendation/tests -q
67 passed
0 failed
```

The previous count was 65; the new cache test and service-account configuration test add two passing tests.

### Data

```text
python -m unittest discover -s data/tests -p "test_*.py" -q
Ran 135 tests
OK
```

### Firestore rules

```text
npm.cmd run test:rules -- --config tools/tmp/rules-firebase.json
43 passed
0 failed
```

The isolated emulator ran on port 8081; the live demo data was not cleared.

### Benchmark

The Phase 1 scoring benchmark remains the only measured CPU result:

```text
120 artworks, 2,000 iterations
Mean: 0.7051 ms per recommendation call
```

The performance changes do not change scoring. No before/after image/device benchmark is claimed because the device was unauthorized and the Emulators were not running.

### APK

`flutter build apk --debug` with the existing local Emulator configuration:

```text
SUCCESS
app/build/app/outputs/flutter-apk/app-debug.apk
```

No remote release APK was built because no public API URL exists.

---

## 4. Render Free Deployment Trial

### 4.1 Backend compatibility

The existing FastAPI backend is a normal Python web service and is suitable for Render’s Python runtime:

- FastAPI entry point: `services/recommendation/app/main.py`
- App object: `app.main:app`
- Start command: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
- Health endpoint: `/health`
- Dependencies: FastAPI, Uvicorn, Pydantic settings, Firebase Admin
- Firebase Admin uses the standard Application Default Credentials path, with a new optional service-account JSON environment path.

No backend architecture rewrite was required for Render.

### 4.2 Configuration prepared

**New file:** `render.yaml`

- Web service type
- Python runtime
- **Free plan**
- Root directory `services/recommendation`
- Build command `pip install .`
- Start command with Render `$PORT`
- Health check `/health`
- Non-secret production mode settings
- `sync: false` placeholders for:
  - `ARTTASTE_FIREBASE_PROJECT_ID`
  - `FIREBASE_SERVICE_ACCOUNT_JSON`

No secret is stored in `render.yaml`.

**New file:** `scripts/build-remote.ps1`

Requires a public HTTPS API URL, rejects localhost/loopback addresses, and builds a release APK with:

```text
APP_ENV=production
USE_FIREBASE_EMULATOR=false
API_BASE_URL=<provided URL>
RECOMMENDATION_TIMEOUT_SECONDS=90
```

No Render URL is hardcoded.

### 4.3 Firebase connection preparation

`services/recommendation/app/core/firebase.py` now supports:

```text
FIREBASE_SERVICE_ACCOUNT_JSON
```

When present, it is parsed as a service-account object and passed to `firebase_admin.credentials.Certificate`. No credential is logged or returned. The existing local ADC path and Emulator path remain unchanged.

Test:

```text
test_production_initialization_accepts_environment_service_account
```

### 4.4 Deployment status

**Not deployed.**

Reasons:

1. No Render account/API access was available in this environment.
2. No `RENDER_API_KEY` was present.
3. No `FIREBASE_SERVICE_ACCOUNT_JSON` was present.
4. Production Firebase/Firestore data and backend credentials could not be verified.
5. Creating a Render service without explicit authorization/account access was not attempted.

**No public API URL exists.**

**No remote health check was performed.**

**No billing, credit card, paid plan, or paid add-on was used.**

### 4.5 Render cold start

Render Free spins down after 15 minutes of inactivity and takes about one minute to wake. The remote build uses a 90-second API timeout.

This is a presentation/UX limitation, not a reason to add artificial keep-alive traffic.

### 4.6 Manual steps required

To complete the trial, the user must:

1. Sign in to a Render account and verify that a **Free** web service can be created without a payment method.
2. If Render requires a credit card, billing account, or paid plan — **stop**.
3. Create a Firebase service account for the existing Spark project. Do not paste it into source control or chat.
4. Place it in Render only as the `FIREBASE_SERVICE_ACCOUNT_JSON` secret.
5. Set `ARTTASTE_FIREBASE_PROJECT_ID` for the existing project.
6. Confirm or import production Firestore catalog/profile data only with explicit approval.
7. Create the Free service from `render.yaml`.
8. Verify `/health` and `/v1/recommendations` with a real Firebase ID token.
9. Run:
   ```powershell
   .\scripts\build-remote.ps1 -ApiBaseUrl https://<render-service>.onrender.com
   ```
10. Install the resulting release APK on the phone and test on mobile data.

---

## 5. Android Status

- Local debug APK build: **SUCCESS**.
- Local demo configuration: preserved.
- Remote release APK: **not built**.
- Remote API URL: **not available**.
- Physical independent-phone test: **not performed**.
- Device status during the session: ADB `unauthorized`; no device interaction was claimed.

No release APK is represented as complete.

---

## 6. Local Demo Status

- Local demo start scripts (`present.cmd`, `scripts/present.ps1`) were not changed.
- Local Emulator API configuration remains.
- Existing Emulator export remains on disk.
- The local demo was not made dependent on Render.
- Existing uncommitted work was preserved.
- No R2 object or bucket was changed.
- No Firebase data was deleted, reset, or seeded.

The local Emulators were not running at the end of this phase; that is an environment state, not a data deletion.

---

## 7. Final Decision

### Classification

**Blocked for Part B / independent-phone deployment.**

The performance work is complete and tested. The Render backend is compatible in principle and configuration is prepared, but deployment cannot be completed safely without:

- an authorized Render Free account,
- a production Firebase service account,
- confirmed production Firestore data,
- explicit approval for production data operations.

### Is it safe to proceed to Rare Art/profile features?

**Not yet.** The independent-phone deployment is the highest-priority unresolved dependency. Rare Art and profile work should wait until the remote backend and release APK are verified, or at minimum until the deployment prerequisites are supplied.

### Is the local demo preserved?

**Yes.** No local Emulator data, R2 resource, or local demo configuration was intentionally changed.
