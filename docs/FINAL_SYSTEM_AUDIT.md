# ArtTaste Final System Audit

**Date:** 2026-12-01  
**Scope:** Full-system verification, stabilization, and presentation readiness  
**Status:** Ready for classroom demonstration under the local-service conditions documented below

## 1. Architecture Summary

ArtTaste is a Flutter client backed by Firebase Authentication, Cloud Firestore, a Python/FastAPI recommendation service, and Cloudflare R2 image delivery.

```mermaid
flowchart LR
    Phone[Flutter Android app] -->|Email/password| Auth[Firebase Auth Emulator]
    Phone -->|Profiles, catalog, interactions| FS[Cloud Firestore Emulator]
    Phone -->|Bearer Firebase ID token| API[FastAPI recommendation service]
    API -->|Verify token| Auth
    API -->|Profile, catalog, dislikes| FS
    API -->|Ranked recommendations| Phone
    Phone -->|HTTPS image requests| R2[Cloudflare R2]
```

### Frontend

- Entry point: `app/lib/main.dart`
- App shell: `app/lib/app/app.dart`
- Routing: GoRouter in `app/lib/app/router.dart`
- State: Riverpod providers and repositories
- Feature folders: auth, onboarding, catalog, recommendations, interactions, profile, preferences, home, splash, debug

### Backend

- FastAPI app: `services/recommendation/app/main.py`
- Recommendation route: `services/recommendation/app/api/recommendations.py`
- Domain models: `app/domain/recommendation.py`, `app/domain/profile.py`
- Scoring: `app/domain/scoring.py`
- Repositories: Firestore profile, catalog, and interactions

### Data and images

- Firebase Auth: account identity and ID tokens
- Firestore: `users`, `users/{uid}/interactions`, `artworks`, `artists`
- Recommendation catalog: Firestore `artworks` in the authenticated path
- R2: public artwork image delivery; the app supplies a stable non-sensitive User-Agent
- Local data: Met dataset plus Commons pilot, seeded into the Emulator

## 2. Verified User Journeys

| Journey | Verification | Result |
|---|---|---|
| Registration | Flutter auth tests; registration flow exists in app | Passed in automated tests |
| Login | Flutter tests + live demo session | Existing demo session worked |
| Auth persistence | Existing demo session restored after relaunch | Passed on device |
| Logout | Automated profile/auth test | Sign-out controller invoked; current demo not disrupted |
| Re-login | Existing account remains in Auth Emulator | Data preserved; not explicitly re-entered in final pass |
| Unauthenticated API | Live request without token | 401 |
| Invalid token | Live request with invalid bearer token | 401 |
| Backend token verification | Live authenticated request | 200 |
| Onboarding navigation | Flutter tests and prior physical verification | Passed |
| Onboarding images | Automated resolver tests; prior physical verification of final three steps | Passed |
| Preference persistence | Repository tests + live profile read | Passed |
| Preference editing | Preferences tests | Passed |
| Updated profile reaches API | Live temporary profile request | Passed |
| Feed loading | Flutter tests + device | Passed |
| Recommendation ranking | Engine tests + live API | Correct multi-preference ordering |
| Sponsored first | Flutter tests + physical device | Passed |
| Like/save | Flutter interaction tests + physical demo state | Passed |
| Dislike exclusion | Live API check | Disliked artwork absent |
| Discovery sections | Feed/domain tests | New to ArtTaste, Beyond the Familiar, Explore a Feeling preserved |
| Collection | Saved/liked tests + profile counts | Passed |
| My Preferences navigation | Profile screen tests | Passed |
| My ArtTaste profile | Physical device + tests | Passed |
| ArtTaste Identity | Unit tests + profile stream test + physical | Passed |
| Image delivery | Three live HEAD checks | 200 image/jpeg |
| Image fallback | Widget tests | Passed |

## 3. Recommendation Verification

The earlier concern was a real normalization bug, not merely an unexpected recommendation.

### Root cause

The scorer previously removed a selected preference category from the denominator when an artwork lacked metadata for that category. A metadata-sparse work could therefore receive a higher normalized score from one category than a metadata-rich work matching several categories.

### Current behavior

- Selected categories remain in the denominator.
- Missing metadata contributes zero.
- Weights are unchanged.
- Multi-preference matches rank above type-only matches.
- Deterministic tie-breaking and the two-per-artist diversity cap remain.
- Excluded types and disliked artworks are filtered.
- Fallback discovery is preserved.

Live verification with Painting + Nature + Landscape produced:

```text
Top ID: met_437683
Score: 0.8125
Matched: artworkTypes, themes
Explanation: Matches type: painting; theme: landscape
```

After disliking that work:

```text
Top ID: met_437680
Disliked ID present: false
```

This confirms correct end-to-end propagation from Firestore profile to FastAPI to ranked output.

## 4. Confirmed Issues and Severity

| Issue | Severity | Status |
|---|---|---|
| Default rules-test command conflicts with the live demo Firestore port 8080 | Informational / test-environment | Not an app defect; isolated-port run passed 43 tests |
| App depends on local Emulator, FastAPI, USB cable, and ADB reverse | Informational / architectural limitation | Expected for the course demo; documented |
| Recommendation is rule-based, not learned | Informational / design limitation | Intended and documented |
| Fresh registration/logout not performed physically in final pass | Informational / verification limitation | Automated tests cover; demo session preserved |
| Not every R2 object audited individually | Informational / verification limitation | Three representative HEAD requests succeeded |
| Profile login fallback is not normally reachable through the global router | Minor / UX fallback | Global router sends unauthenticated users to `/sign-in`; profile still supports the action |

No critical or important application defect was found in this final audit.

## 5. Fixes Applied During This Audit

No corrective source-code change was required in the final audit.

Existing uncommitted Phase 6.5 changes are present and verified:

- My ArtTaste profile screen
- Profile header replacement
- ArtTaste Identity classifier
- Saved/liked collection toggle
- Liked interaction repository/provider
- Profile and identity tests

No recommendation, schema, deployment, production Firebase, or R2 changes were made in this audit.

## 6. Demo Data and Environment

Current Emulator state after verification:

```text
Auth users:       1 existing demo account
Artworks:       132
Artists:         33
Users:            1
```

Temporary audit accounts and their interactions were removed.

Running services observed:

```text
Auth Emulator:       127.0.0.1:9099
Firestore Emulator:  127.0.0.1:8080
Emulator UI:         127.0.0.1:4000
FastAPI:             127.0.0.1:8000
```

The physical phone was connected and ADB reverse mappings were present.

## 7. Presentation Readiness

The project is ready for the classroom demonstration **provided that**:

1. The laptop remains powered on.
2. Firebase Auth/Firestore Emulators and FastAPI remain running.
3. The existing `firebase/emulator-data` export is preserved.
4. The Xiaomi is connected by USB.
5. ADB reverse is configured for 9099, 8080 and 8000.
6. The installed build is the current debug APK.
7. The presenter signs in with the existing demo account.

The project is **not** a standalone mobile application and has not been deployed to production. Closing the laptop stops the services and prevents authentication, catalog loading, and recommendation requests.

## 8. Remaining Risks

- Local Emulator state can be lost if the Emulator is stopped without export.
- USB disconnection removes ADB reverse.
- A classroom network is not used by the current architecture.
- The 132-artwork catalog is finite.
- R2 availability affects network images; fallbacks handle failures.
- No production analytics or recommendation-quality evaluation is implemented.
- Source changes are uncommitted; no commit or push was performed.

## 9. Overall Assessment

ArtTaste is **stable and ready for the planned local classroom demonstration** under the stated conditions. The principal user journeys are implemented, the recommendation relevance issue is corrected, all automated suites pass, the debug APK builds and installs, and the profile was physically verified. The remaining limitations are architectural or environmental rather than blocking defects.
