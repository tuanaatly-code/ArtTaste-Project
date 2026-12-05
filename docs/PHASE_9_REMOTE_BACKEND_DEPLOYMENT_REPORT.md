# Phase 9 — Remote Backend Deployment Report

**Date:** 5 December 2026  
**Status:** **Blocked before deployment by user-approved production constraints**  
**Render service:** Not created  
**Production Firebase:** Not modified  
**Physical remote-device test:** Not possible yet

---

## 1. Deployment Status

| Step | Status |
|---|---|
| Published/local repository audit | **Completed** |
| Render Free feasibility audit | **Completed** |
| Firebase Spark feasibility audit | **Completed** |
| Backend production-readiness audit | **Completed** |
| Render service created | **No** |
| Backend deployed | **No** |
| Public HTTPS backend URL | **None** |
| Firebase production rules/indexes changed | **No** |
| Production catalog/users changed | **No** |
| Android remote build | **Not built** |
| Physical device tested without laptop/emulators | **Not tested** |

The user selected: **do not modify production Firebase; stop.** No external deployment resource was created.

---

## 2. What Was Inspected

- Published repository `tuanaatly-code/ArtTaste-Project`
- `render.yaml`
- `services/recommendation/` FastAPI app, config, Firebase Admin initialization, repositories, `/health`, tests
- `services/recommendation/pyproject.toml`
- `firebase/firestore.rules` and `firebase/firestore.indexes.json`
- Flutter `AppConfig`, Firebase bootstrap/emulator separation, recommendation repository
- `scripts/build-remote.ps1`
- Current Render tooling/authentication
- Firebase CLI/ADC/service-account availability
- Production project identifiers: `arttaste-5f8bc` from the local Android/iOS/Flutter client configuration
- Official Render Free and Firebase pricing/limits documentation

No secret values were printed or stored.

---

## 3. Render Free Feasibility

### Code fit

The backend is suitable for Render Free:

- Python 3.11+ (`pyproject.toml` requires `>=3.11`)
- FastAPI + uvicorn + Firebase Admin dependencies
- Stateless request handling
- No persistent local file is required for production recommendations; the authenticated path reads the Firestore catalog
- Local JSON catalog is only used by the development-only preview endpoint, which is disabled in production
- No background worker, database migration, or persistent disk is needed
- `/health` is a safe, credential-free health check
- `pip install .` is the configured build command

### `render.yaml` settings

The existing file is technically consistent with the requested deployment:

```text
Service:       arttaste-recommendation-trial
Runtime:       python
Plan:          free
Root:          services/recommendation
Build:         pip install .
Start:         uvicorn app.main:app --host 0.0.0.0 --port $PORT
Health check:  /health
Auto deploy:   false
```

The two secret values remain `sync: false`:

- `ARTTASTE_FIREBASE_PROJECT_ID`
- `FIREBASE_SERVICE_ACCOUNT_JSON`

No duplicate service should be created.

### Free-tier limitations

Per Render's official Free plan documentation:

- Free web services spin down after **15 idle minutes**
- Wake-up takes about **one minute**
- 750 free instance hours per workspace/month
- Ephemeral filesystem; no persistent disk
- Single instance only
- Render may restart the service at any time

The backend does not need local persistence, so the ephemeral filesystem is acceptable. The main user-visible trade-off is a cold-start delay. The Flutter app supports `RECOMMENDATION_TIMEOUT_SECONDS`, so a remote debug build should use a 90-second timeout.

Official source: [Deploy for Free — Render Docs](https://render.com/docs/free)

### CORS

There is no CORS middleware. This is acceptable for the Android client, which makes a native HTTPS request with an Authorization header. If a browser client is added later, CORS must be configured explicitly. No CORS change is required for this phase.

---

## 4. Firebase Spark Feasibility

Firebase Spark supports what this backend needs:

- Firebase Authentication email/password — free Spark tier, with a 3,000 daily-active-user limit
- Cloud Firestore — free Spark quota: 1 GiB stored data, 50,000 document reads/day, 20,000 writes/day, 20,000 deletes/day, 10 GiB/month outbound
- Firebase Admin SDK authentication with a service account — no Blaze upgrade required for Auth/Firestore Admin use

Firebase Cloud Storage is **not required**. Artwork images remain on the existing public Cloudflare R2 delivery URLs. R2 is unchanged.

Cloud Storage on new Spark projects is restricted, but this project does not use Firebase Storage or profile-photo upload.

Official sources:

- [Firebase pricing plans](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)
- [Cloud Firestore usage and limits](https://firebase.google.com/docs/firestore/quotas)
- [Firebase Authentication](https://firebase.google.com/docs/auth)
- [Cloud Storage billing changes after September 2024](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024)

---

## 5. Backend Security and Production Configuration

### Good

- Production config rejects Emulator mode.
- Production config rejects preview mode.
- `/health` returns only status/service/environment.
- Firebase Admin accepts credentials through `FIREBASE_SERVICE_ACCOUNT_JSON`; it is not logged.
- No service-account JSON is committed.
- No local Firestore emulator is required in production.
- The production catalog is read through Firebase Admin from Firestore.
- The backend only reads catalog/profile/interactions; it does not write production data.

### Required Render variables

Names only:

```text
ARTTASTE_ENVIRONMENT=production
ARTTASTE_ENABLE_PREVIEW=false
ARTTASTE_FIREBASE_EMULATOR_MODE=false
ARTTASTE_FIREBASE_PROJECT_ID=arttaste-5f8bc
FIREBASE_SERVICE_ACCOUNT_JSON=<secret JSON; never paste in chat>
```

No `ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST` or `ARTTASTE_FIRESTORE_EMULATOR_HOST` may be set in Render production.

### Production blocker

No Firebase Admin service-account credential is available in this session:

- `GOOGLE_APPLICATION_CREDENTIALS` is unset
- No ADC file is present
- No local service-account file exists
- Firebase CLI/ADC is not authenticated
- No Render CLI/API credential is configured

The backend cannot verify production Firebase tokens or read production Firestore until the user supplies a service account directly to Render.

---

## 6. Production Firebase Readiness

### Confirmed identifiers

The local client configuration points at Firebase project:

```text
arttaste-5f8bc
```

This is the project ID that would be used for a production build.

### Not verified

Without a service account or Firebase CLI authentication, I could not verify:

- Whether production Auth email/password is enabled
- Whether production Firestore contains artworks/artists
- Whether production rules/indexes match the tested repository versions
- Whether the demo account exists in production
- Whether production user/profile documents are initialized

An unauthenticated Firestore REST request returned `403`, which is expected under normal Firestore rules and is **not** evidence that data exists or is absent.

### User decision

**No production rules, indexes, catalog data, or user accounts will be modified.**

### What remains unavailable if production Firestore is not ready

The deployed backend can still start and serve `/health`, but the Android app will not have a usable remote experience:

- **Empty production catalog** → empty For You, Discover, artwork detail, Hidden Gems, and other recommendation sections
- **Rules/indexes not deployed** → profile creation, preferences, likes, dislikes, and saves can be denied
- **Auth email/password not enabled** → login and registration fail
- **No production account** → the emulator demo account cannot be used remotely
- **No production data** → no remote catalog can be displayed

Deploying Render alone does **not** modify production Firebase; it would be a read-only consumer with a service account. However, it cannot be called a working remote app until production has the required Auth/catalog/rules state.

---

## 7. Android Remote Configuration

No Android code change is needed for the remote URL.

`AppConfig.apiBaseUrl` is compile-time:

```text
--dart-define=API_BASE_URL=https://<render-service>.onrender.com
```

Remote debug build plan once a URL exists:

```powershell
flutter build apk --debug `
  --dart-define=APP_ENV=production `
  --dart-define=USE_FIREBASE_EMULATOR=false `
  --dart-define=API_BASE_URL=https://<service>.onrender.com `
  --dart-define=RECOMMENDATION_TIMEOUT_SECONDS=90
```

This preserves the local emulator defaults when those defines are absent.

`scripts/build-remote.ps1` already rejects localhost/LAN URLs and builds with a 90-second timeout, but it builds **release**, not the requested debug APK. No change was made.

No remote APK was built because no HTTPS backend URL exists.

---

## 8. Tests

Local baseline re-run in this phase:

```text
Flutter tests:       168 passed
Backend tests:        72 passed
Data tests:          135 passed
Firestore rules:      46 passed
Flutter analyze:     No issues
Debug APK build:     Successful
```

This local APK still points to the local/emulator configuration; it is **not** a remote build.

No application code was changed in Phase 9.

---

## 9. Exact Firebase Service-Account Instructions

Do not paste the JSON or any key into chat.

### Create the credential

1. Open [Firebase Console](https://console.firebase.google.com/) and select project **`arttaste-5f8bc`**.
2. Project settings (gear) → **Service accounts**.
3. Under **Firebase Admin SDK**, select **Generate new private key**.
4. Confirm generation. A JSON file downloads to your computer.
5. Do not move that file into the repository, a `.env` file, or this workspace.

### Minimum permissions

The supported, least-risk route is the Firebase-generated Admin SDK service account, which carries the **Firebase Admin SDK Administrator Service Agent** role.

If you require a stricter custom account, the backend only needs to:

- read Auth user records for `check_revoked`
- read Firestore catalog/profile/interaction documents

A least-privilege starting point is:

- `roles/firebaseauth.viewer`
- `roles/datastore.viewer`

Verify the custom role combination in a non-production/staging project before relying on it. The standard Firebase Admin SDK service account is broader but is the documented, supported route for this demo. Do not grant Editor/Owner unless necessary.

### Add it to Render

1. Render Dashboard → your service → **Environment**.
2. Add secret **`FIREBASE_SERVICE_ACCOUNT_JSON`**.
3. Paste the **entire JSON content** as the value, or a minified single-line JSON version if the field rejects multiline input.
4. Add **`ARTTASTE_FIREBASE_PROJECT_ID`** = `arttaste-5f8bc`.
5. Confirm `ARTTASTE_ENVIRONMENT=production`, `ARTTASTE_ENABLE_PREVIEW=false`, and `ARTTASTE_FIREBASE_EMULATOR_MODE=false`.
6. Mark the JSON variable secret; save.
7. Do not commit, copy into the repo, or send the value in chat.
8. Tell me only: “Render environment configured” and the service HTTPS URL.

Do not attempt authenticated deployment tests until you confirm the Render env variable is set.

---

## 10. Exact Render Dashboard Instructions

Repository: [tuanaatly-code/ArtTaste-Project](https://github.com/tuanaatly-code/ArtTaste-Project)

1. Sign in to [Render Dashboard](https://dashboard.render.com/) without adding a payment method.
2. Choose **New → Blueprint** (or **New → Web Service** if Blueprint does not detect the repository).
3. Connect/authorize the public GitHub repository `tuanaatly-code/ArtTaste-Project`.
4. Select branch `main`.
5. Render should detect `render.yaml`. Confirm:
   - name: `arttaaste-recommendation-trial`
   - type: Web Service
   - runtime: Python
   - plan: **Free**
   - root directory: `services/recommendation`
   - build: `pip install .`
   - start: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
   - health check: `/health`
   - auto deploy: **off**
6. If using the dashboard form instead of Blueprint, use those exact values.
7. Add the environment variables from section 9.
8. If Render asks for a payment method or a paid instance, **stop**; do not proceed.
9. Click **Create/Deploy** once; do not create another service.
10. Wait for the build and health check. The first request may take about a minute after idle sleep.
11. Open `https://<service>.onrender.com/health` and confirm it returns status `ok`.
12. Send me the **HTTPS service URL only**. Do not send environment values.

---

## 11. What Would Change After the User Confirms

Once the service URL and Render environment confirmation are available:

1. Verify `/health` over HTTPS.
2. Build a **debug APK** with the remote HTTPS URL and disabled emulator mode.
3. Confirm the APK contains no localhost/LAN endpoint.
4. Stop local FastAPI and Firebase emulators.
5. Test login, registration, feed/recommendations, detail, interactions, profile/preferences, Hidden Gems, and cold-start recovery on the physical device.
6. Record actual pass/fail results; do not claim success until then.

Production Firestore writes/rules deployment remain prohibited unless separately approved.

---

## 12. Remaining Blockers

1. **Render service not created** — user will create it in the Render Dashboard using the Free plan.
2. **`FIREBASE_SERVICE_ACCOUNT_JSON` not configured** — user will add it directly in Render.
3. **Production Firebase readiness unconfirmed** — no production Firestore/Auth data inspection was possible without credentials.
4. **No remote HTTPS URL** — Android remote build cannot be produced.
5. **Physical remote test not performed** — local services remain the working demo configuration.
6. **No production Firebase changes permitted** — if production data/rules/auth are not already ready, features listed in section 6 remain unavailable.

No paid service, billing method, Render resource, Firebase production change, R2 change, commit, or deployment was made.
