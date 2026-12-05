# Phase 9.2 — Production vs Emulator Data Audit

**Date:** 5 December 2026  
**Render backend:** `https://arttaste-recommendation-trial.onrender.com`  
**Production Firebase project:** `arttaste-5f8bc`  
**Scope:** Read-only investigation; no writes, imports, deployments, or account changes

---

## 1. Executive Summary

The ArtTaste catalog was imported into the **local Firebase Emulator**, not into production Firestore.

Direct authenticated production reads found:

- Production Firestore database exists
- `artworks` collection contains **no documents**
- `artists` collection contains **no documents**
- `sponsored_content` contains **no documents**

The Flutter app defaults to production Firebase, but its default production Firestore is therefore empty. The local emulator export contains the catalog data.

The existing import scripts are deliberately Emulator-only:

- `seed_firestore.py` requires `--emulator`, a loopback emulator host, and the fixed `demo-arttaste` project. Production import is explicitly not implemented.
- `import_catalog.py` only applies writes with `--emulator`, `demo-arttaste`, loopback Firestore, and anonymous emulator credentials.

No evidence of a production catalog import was found.

---

## 2. Files and Scripts Inspected

- `data/scripts/seed_firestore.py`
- `data/scripts/import_catalog.py`
- `data/scripts/README.md`
- `firebase/README.md`
- `firebase/firebase.json`
- `firebase/firestore.rules`
- `firebase/firestore.indexes.json`
- `firebase/emulator-data/`
- `data/curated/artworks.json`
- `data/curated/artists.json`
- `data/reports/`
- `docs/ARTTASTE_PROJECT_REPORT.md`
- `docs/PHASE_2_IMPLEMENTATION_REPORT.md`
- `docs/NEXT_DEVELOPMENT_ROADMAP.md`
- Root README and earlier phase reports
- Flutter `firebase_options.dart`, Firebase bootstrap/emulator config
- Backend config and Render deployment docs
- Git history for import/seed files and related commits

---

## 3. Firebase Project IDs

Non-secret project identifiers:

| Location | Project ID |
|---|---|
| Flutter production configuration | `arttaste-5f8bc` |
| Android `google-services.json` | `arttaste-5f8bc` |
| iOS `GoogleService-Info.plist` | `arttaste-5f8bc` |
| Flutter Emulator mode | `demo-arttaste` |
| Backend local Emulator mode | `demo-arttaste` |
| Backend Render production setting | configured externally as `ARTTASTE_FIREBASE_PROJECT_ID`; name only |
| Firebase CLI target project list | `arttaste-5f8bc` present |

The app's default is production Firebase. Emulator mode is opt-in through `USE_FIREBASE_EMULATOR=true` and uses a separate `demo-arttaste` configuration.

---

## 4. Import History and Target Environment

### `seed_firestore.py`

Verified from the script:

- Default is a read-only dry run.
- The only write mode is `--emulator`.
- Requires `FIRESTORE_EMULATOR_HOST`.
- Requires a loopback host: `localhost`, `127.0.0.1`, or `::1`.
- Uses the fixed project `demo-arttaste`.
- Uses `AnonymousCredentials`.
- Rejects a pre-existing Admin app.
- Production import is explicitly **not implemented**.

### `import_catalog.py`

Verified from the script:

- Default mode is validation/plan only.
- `--apply` requires `--emulator`.
- Requires `demo-arttaste`.
- Requires loopback Firestore.
- Rejects `GOOGLE_APPLICATION_CREDENTIALS`.
- Uses anonymous emulator credentials.
- No production import path exists.

### Documentation

`data/scripts/README.md` explicitly says:

- The fixed demo project is `demo-arttaste`.
- Emulator host must be loopback.
- Production import is not implemented.
- No production import is authorized by the pipeline.

`docs/ARTTASTE_PROJECT_REPORT.md` states that the local Emulator is intentionally seeded with the curated data and that the production database is not used.

### Git history

Import/seed-related commits concern the Emulator importer and tests. No commit or documented command was found that imports the catalog into `arttaste-5f8bc`.

---

## 5. Evidence of Emulator Catalog Data

### Local dataset

The curated dataset files exist:

- `data/curated/artworks.json`
- `data/curated/artists.json`

The importer's expected canonical counts are:

- **120 artworks**
- **29 artists**

### Local emulator export

`firebase/emulator-data` exists and contains:

- `firebase-export-metadata.json` for Firebase CLI 15.36.0
- A Firestore export (`firestore_export`)
- An Auth export (`auth_export`)

Direct read-only inspection of the Firestore export found:

- `artworks` strings
- `artists` strings
- `met_436617`
- `met_437680`
- `artist_frans_hals`
- `artist_alfred_sisley`
- `artworkId` and `artistId` fields

Local Auth export count: **1** account (identity intentionally not inspected or reported).

**Evidence classification:** the local emulator export contains catalog data. The exact emulator document count is **LIKELY 120/29** based on the canonical dataset, importer verification logic, and export evidence; the export is a binary Firestore export and was not opened through a running emulator.

---

## 6. Evidence of Production Catalog Data

### Authenticated read-only check

Using the already-authorized local Firebase CLI credential, the following read-only GET requests were made against:

```text
projects/arttaste-5f8bc/databases/(default)
```

Results:

| Collection | HTTP status | Documents returned |
|---|---|---:|
| `artworks` | 200 | **0** |
| `artists` | 200 | **0** |
| `sponsored_content` | 200 | **0** |

The production database itself exists:

```text
projects/arttaste-5f8bc/databases/(default)
Type: FIRESTORE_NATIVE
Location: eur3
```

The empty-result responses were successful collection reads, not permission-denied responses.

### Production Auth

A fake login probe returned `INVALID_LOGIN_CREDENTIALS`, indicating the production Auth API/key is reachable and email/password appears enabled. No account was created or logged in.

### Render

`/health` returns 200 with `environment: production`. That does not create or prove catalog data.

**Conclusion:** Production `artworks` and `artists` are **NOT PRESENT** by direct authenticated collection reads. The production backend therefore cannot return a real catalog until production data is populated by an approved process.

---

## 7. Authentication and Permission Limitations

- A local Firebase CLI authorization was already present and was used only for read-only project/collection checks.
- No service-account JSON, access token, refresh token, or private credential is included in this report.
- The Render service account is configured remotely and was not inspected.
- Production `users` and `users/{uid}/interactions` were not inspected because they are user-scoped and no approved production test account/UID was confirmed.
- No login was attempted with guessed credentials.
- No Firebase Console project or render environment settings were changed.

### Security note

During the audit, the Firebase CLI authentication status command emitted token material into the tool session (not into this report, repository, or files). No token value is reproduced here. For security hygiene, treat the local Firebase CLI authorization as exposed and re-authenticate it (`firebase logout`, then `firebase login`) when convenient. No production project configuration is changed by doing so.

---

## 8. Collection Verification Table

| Collection | Environment | Status | Evidence |
|---|---|---|---|
| `artworks` | Emulator | **VERIFIED** | Catalog IDs and `artworks` data present in emulator export; curated dataset exists |
| `artists` | Emulator | **VERIFIED** | Artist IDs and `artists` data present in emulator export; curated dataset exists |
| `artworks` | Production | **NOT PRESENT** | Authenticated Firestore GET, 200, zero documents |
| `artists` | Production | **NOT PRESENT** | Authenticated Firestore GET, 200, zero documents |
| `sponsored_content` | Production | **NOT PRESENT** | Authenticated Firestore GET, 200, zero documents |
| `users` | Production | **UNVERIFIED** | User-scoped; not inspected; no approved account |
| `users/{uid}/interactions` | Production | **UNVERIFIED** | Requires an approved UID/account |
| `interactions` (legacy) | Production | **UNVERIFIED** | Not inspected |
| Production Firestore database | Production | **VERIFIED** | FIRESTORE_NATIVE, `eur3` |
| Production Auth API | Production | **VERIFIED reachable** | Fake login returned `INVALID_LOGIN_CREDENTIALS` |
| Production rules/indexes | Production | **UNVERIFIED** | No read-only rules/index metadata check was performed |
| Backend Firestore catalog read | Production | **NOT APPLICABLE / LIKELY EMPTY** | Production collections are empty; no authenticated backend call was made |

---

## 9. Exact Remaining Blockers

1. **Production catalog is empty.** The app cannot show a real Discover/For You/detail feed using production Firestore.
2. **No approved production test account** has been confirmed.
3. **`users` and interaction data are unverified**, and no user-scoped read is safe without an approved account.
4. **Production rules/indexes remain unverified.**
5. **No production data import is authorized or implemented** by the current scripts.
6. **Physical-device read-only testing cannot proceed meaningfully** without a populated catalog and an approved account.

Do not treat the local emulator catalog as production evidence.

---

## 10. Recommended Next Step

No production change is authorized in this phase.

To make a remote read-only test possible, one of these decisions is required:

1. **Explicitly approve a separate production catalog import** (artists and artworks only), including rules/index readiness, or
2. **Use a dedicated approved staging Firebase project** with the catalog seeded there, or
3. **Stop the remote production verification** and keep the verified local emulator demo.

If option 1 is selected, it must be treated as a separate, explicitly authorized production-data operation with a dry run, rules/index review, and a read-only verification phase. Do not seed production silently.

Until then:

- Backend health: verified
- Production catalog: verified empty
- Production `artworks`/`artists`: not present
- Production user/interaction data: unverified
- Physical-device remote test: blocked

No production documents, users, rules, indexes, Render resources, billing, R2 resources, application code, or local emulator data were modified.
