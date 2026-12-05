# Phase 9 — Remote Backend Verification Report

**Date:** 5 December 2026  
**Render URL:** `https://arttaste-recommendation-trial.onrender.com`  
**Health:** `https://arttaste-recommendation-trial.onrender.com/health`  
**Status:** **Partially verified — backend reachable, production Firebase data/auth not fully verifiable, physical-device test not performed**

---

## 1. Render Health Result

| Check | Result |
|---|---|
| `GET /health` | **200 OK** |
| Response | `{"status":"ok","service":"arttaste-recommendation","environment":"production"}` |
| Response time | **0.5 seconds** (service was already awake) |
| `GET /openapi.json` | **200 OK** |
| Routes exposed | `/v1/recommendations`, `/v1/recommendations/preview`, `/health` |
| `GET /docs` | **200 OK** |

The backend is reachable over HTTPS and reports the production environment. `/health` contains no credentials or private data.

---

## 2. Production Configuration Inspection

### Backend

The published code confirms:

- Production rejects Firebase Emulator mode.
- Production rejects preview mode.
- `FIREBASE_SERVICE_ACCOUNT_JSON` is read from the server environment only.
- Firebase Admin initializes with a service account or Application Default Credentials.
- Firestore is read through the Admin SDK.
- The authenticated recommendation path requires a verified Firebase ID token.
- `/health` is deliberately credential-free.
- No persistent local filesystem data is required for the authenticated path.
- Python dependencies are installable from `pyproject.toml`.

### Endpoint behavior

| Probe | Result | Interpretation |
|---|---|---|
| `GET /health` | 200 | Service alive |
| `GET /v1/recommendations` without token | **401** | Bearer authentication is enforced |
| `GET /v1/recommendations` with invalid token | **401** | Invalid credentials are rejected |
| `POST /v1/recommendations/preview` with valid request shape | **404** | Preview disabled in production |
| `POST /v1/recommendations/preview` with malformed body | 422 | FastAPI validation runs before the disabled-route check; not a data/security exposure |

A 200 health response is **not** proof that Firebase Admin and production Firestore are correctly configured.

---

## 3. Production Firebase Read-Only Checks

### Project

The local production client configuration identifies:

```text
arttaste-5f8bc
```

### Auth reachability

A read-only Auth API probe using a non-existent test identifier returned:

```text
HTTP 400
INVALID_LOGIN_CREDENTIALS
```

This indicates:

- The production Firebase client API key is valid.
- The Identity Toolkit endpoint is reachable for project `arttaste-5f8bc`.
- Email/password authentication appears to be enabled rather than disabled.
- No user or production data was created.

This does **not** prove that an existing production account is available or that Firestore profile data is usable.

### Firestore catalog availability

Unauthenticated Firestore REST access returned **403**, which is expected and does not prove whether catalog data exists.

I could not perform authenticated Firestore reads because:

- No Firebase service-account credential is available to this session.
- No Application Default Credentials are present.
- Firebase CLI/ADC is not authenticated.
- The Render service account is configured inside Render and is not exposed to this agent.

Therefore I could **not** verify:

- Presence of production `artworks`/`artists` documents
- Required production schema
- Production profile/interaction documents
- Production Firestore indexes
- Whether production rules match the tested local rules
- Whether the tested demo account exists in production

No production Firebase data, users, rules, indexes, billing, or project settings were modified.

---

## 4. Free-Tier Findings

### Render Free

- Free web service supports Python.
- 750 free instance hours/month.
- Spins down after 15 idle minutes.
- Wakes in roughly one minute.
- Ephemeral filesystem; no persistent disk.
- Single instance.
- May restart at any time.

The backend is stateless and does not need a persistent disk, so these limits are compatible. The cold-start delay is the main user-facing trade-off.

**Cold-start behavior was not observed in this verification**: the 0.5-second response indicates the service was already awake. A forced 15-minute idle/wake test was not performed.

### Firebase Spark

- Firebase Auth email/password supported on Spark (3,000 daily active users).
- Firestore supported on Spark with the free daily quota.
- Firebase Admin SDK service-account use does not require Blaze for Auth/Firestore.
- Firebase Storage is not used.
- R2 remains the public artwork delivery path.

No paid plan or billing change was made.

Official references:

- [Render Free limits](https://render.com/docs/free)
- [Firebase pricing plans](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)
- [Firestore quotas](https://firebase.google.com/docs/firestore/quotas)

---

## 5. Remote API Configuration

Flutter reads the API base URL at compile time:

```dart
static const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);
```

The remote build was created with:

```powershell
flutter build apk --debug `
  --dart-define=APP_ENV=production `
  --dart-define=USE_FIREBASE_EMULATOR=false `
  --dart-define=API_BASE_URL=https://arttaste-recommendation-trial.onrender.com `
  --dart-define=RECOMMENDATION_TIMEOUT_SECONDS=90
```

A temporary compile-time probe test confirmed, under those exact defines:

- `AppConfig.apiBaseUrl` = remote HTTPS URL
- `AppConfig.environment` = `production`
- `FirebaseEmulatorConfig.enabled` = `false`
- `AppConfig.recommendationTimeout` = 90 seconds

The temporary probe was removed afterward. No application code was changed.

The debug APK also contains the ordinary default literals (`10.0.2.2:8000`, `127.0.0.1:8000`) in its debug kernel because those are source defaults. The compile-time probe confirms the remote build's effective configuration is the HTTPS URL, with emulator mode off.

---

## 6. APK Build

| Item | Value |
|---|---|
| Build command | Remote defines above |
| Build result | **SUCCESS** |
| APK path | `C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste\app\build\app\outputs\flutter-apk\app-debug.apk` |
| Size | 239,919,020 bytes |
| SHA-256 | `31BD825778D3EC4DEB86895C9AE17C85495B79D0CE90C95415C2AD98C6DFED19` |
| Package | `com.arttaste.arttaste` |
| Version | 1.0.0 (versionCode 1) |
| Target SDK | 36 |

This APK is **not committed** to the repository and was not installed on the device during this phase.

---

## 7. Tests

Local baseline executed in this phase:

```text
Flutter tests:       168 passed
Backend tests:        72 passed
Data tests:          135 passed
Firestore rules:      46 passed
Flutter analyze:     No issues
Debug APK build:     Successful
```

The temporary remote-config probe passed and was removed. No application code was modified.

---

## 8. Physical-Device Test Checklist

**Not performed yet.** The following must be completed only after an approved production account/data path is available and with all local services stopped.

### Preconditions

- [ ] Local FastAPI stopped (port 8000 closed)
- [ ] Firebase Auth Emulator stopped (9099 closed)
- [ ] Firestore Emulator stopped (8080 closed)
- [ ] Emulator UI stopped (4000 closed)
- [ ] No local ADB reverse mappings for 8000/9099/8080
- [ ] Phone connected over USB with debugging authorized
- [ ] Approved production test account exists (do not create a new production account without approval)
- [ ] Production Firestore catalog and rules are already ready (no production changes permitted in this phase)
- [ ] Remote APK installed from the path in section 6

### Checks

- [ ] App launches without local services
- [ ] Login with the approved production account succeeds
- [ ] Registration — **do not run** unless production user creation is explicitly approved
- [ ] Discover loads the production catalog
- [ ] For You shows personalized recommendations
- [ ] Artwork detail opens
- [ ] Hidden Gems/other sections render
- [ ] Like — **do not run** unless production interaction writes are explicitly approved
- [ ] Dislike — **do not run** unless production interaction writes are explicitly approved
- [ ] Save — **do not run** unless production interaction writes are explicitly approved
- [ ] Profile/preferences load
- [ ] Profile save/preferences save — **do not run** unless production writes are explicitly approved
- [ ] Cold-start: leave the service idle at least 15 minutes, then verify wake-up within the 90-second client timeout

**Blocker:** the physical test requires production authentication/data and, for interaction/profile checks, production writes. The current instruction set prohibits production user/data changes and no approved production test account/data readiness was confirmed.

---

## 9. Deployment Status

**Partially verified.**

| Area | Status |
|---|---|
| Render HTTPS backend | **Verified reachable** |
| `/health` | **Verified 200** |
| Preview disabled | **Verified 404 for valid request** |
| Auth required on recommendations | **Verified 401 without/invalid token** |
| Production Firebase Auth endpoint/key | **Reachable; email/password appears enabled** |
| Production Firestore catalog/data | **Not verified** |
| Production Firestore rules/indexes | **Not verified** |
| Service-account configuration on Render | **Not inspectable from this session** |
| Remote APK build | **Verified** |
| Remote APK endpoint config | **Verified via compile-time probe** |
| Physical device full test | **Not performed** |
| Cold-start recovery | **Not tested** |
| Production changes | **None** |

Do not describe the application as fully deployed or functional until the physical-device checks succeed with all local services stopped.

---

## 10. Remaining Blockers

1. **Production Firebase data/auth readiness is unconfirmed.** The backend may be healthy while the production catalog is empty or the rules/indexes are not ready.
2. **No approved production test account** was confirmed; the emulator demo account is not production data.
3. **No production writes are permitted**, so registration, likes, saves, profile edits, and preferences writes cannot be exercised on production.
4. **The Render service account cannot be inspected from this session**; its configured project/permissions are unverified.
5. **Cold start** was not forced; only the already-awake `/health` path was measured.

No production Firebase, Render, R2, billing, or local emulator changes were made.
