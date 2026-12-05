# ArtTaste Final Test Report

**Verification date:** 2026-12-01  
**Repository:** `arttaste`  
**Branch:** `main`  
**HEAD:** `04b12f3` (Phase 6.5 source changes are uncommitted)  
**Environment:** Windows, local Firebase Emulator Suite, local FastAPI, physical Xiaomi `24117RN76O`

## 1. Environment Under Test

| Component | Configuration |
|---|---|
| Flutter | 3.50.0 stable |
| Dart | 3.14.0 |
| Python | 3.11.9 |
| Firebase Auth Emulator | `127.0.0.1:9099` |
| Firestore Emulator | `127.0.0.1:8080` |
| Emulator UI | `127.0.0.1:4000` |
| FastAPI | `127.0.0.1:8000` |
| Android device | Redmi `24117RN76O`, serial `595xjjs4obwgugtc` |
| ADB reverse | `9099`, `8080`, `8000` |
| Demo project | `demo-arttaste` |

The live Emulator data was checked before testing:

```text
Auth users:       1 existing demo account
Artworks:       132
Artists:         33
Users:            1
```

No demo account, saved interaction, artwork, artist, or Emulator export was deleted or reset during testing. A temporary integration account and a temporary profile were created only for verification and were removed afterward.

## 2. Flutter Test Suite

### Command

```powershell
cd C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste\app
flutter test
```

### Result

```text
139 tests passed
0 failed
0 skipped
EXIT 0
```

The suite covers authentication widgets, routing and redirect states, onboarding, preferences, recommendation feed, sponsored placement, interaction persistence, saved/liked collection, profile identity, profile navigation, image widgets, Firebase bootstrap, and R2 image helpers.

## 3. Flutter Static Analysis

### Command

```powershell
cd C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste\app
flutter analyze
```

### Result

```text
No issues found!
EXIT 0
```

## 4. Backend Test Suite

### Command

```powershell
cd C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste
services\recommendation\.venv\Scripts\python.exe -m pytest services\recommendation\tests -q
```

### Result

```text
65 passed
0 failed
EXIT 0
```

Backend test distribution:

```text
tests/test_firebase_config.py:     15
tests/test_health.py:               1
tests/test_recommendation_api.py:  27
tests/test_recommendation_engine.py: 15
tests/test_repositories.py:          7
```

These tests use dependency overrides/mocks for most API and repository behavior. They validate token failures, request validation, ranking, exclusions, fallback behavior, profile/catalog repositories, and error mapping.

## 5. Data Test Suite

### Command

```powershell
cd C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste
data\.venv\Scripts\python.exe -m unittest discover -s data\tests -p "test_*.py" -q
```

### Result

```text
Ran 135 tests
OK
EXIT 0
```

This suite is mock/fixture based and validates the Met/Commons data contracts, canonical dataset transformation, importer safety, and R2 migration/merge helpers.

## 6. Firestore Rules Tests

### Attempt 1 — blocked by live demo environment

Command:

```powershell
npm.cmd run test:rules
```

Result:

```text
Firestore Emulator could not start on port 8080
port taken by the running demo Firestore Emulator
EXIT 1
```

This was an environment conflict, not an application failure. The live demo Emulator was deliberately **not stopped**.

### Attempt 2 — isolated emulator on port 8081

Command:

```powershell
npm.cmd run test:rules -- --config tools\tmp\rules-firebase.json
```

The temporary config used an isolated Firestore Emulator on `127.0.0.1:8081`; it did not read or clear the demo data on port 8080.

Result:

```text
43 tests passed
0 failed
0 skipped
EXIT 0
```

Coverage includes owner-only profile access, immutable fields, controlled preference values, onboarding transition rules, interaction ownership, artwork reference checks, immutable interaction fields, anonymous denial, and protected collection writes.

## 7. Live API Integration Checks

These checks used a temporary Auth user and Firestore profile, then removed them.

### Health

```text
GET http://127.0.0.1:8000/health
200 {"status":"ok","service":"arttaste-recommendation","environment":"development"}
```

### Authenticated recommendation

Temporary preferences:

```text
Artwork type: Painting
Themes: Nature, Landscape
```

Observed response:

```text
Top artwork ID:   met_437683
Score:            0.8125
Matched categories: artworkTypes, themes
Explanation:      Matches type: painting; theme: landscape
```

This confirms:

- Firebase ID token verification succeeded.
- The profile was read from Firestore.
- The latest preference values reached the scoring engine.
- The response ordering placed a multi-preference painting match above type-only artworks.
- The response explanation matched the metadata.

### Invalid and missing authentication

```text
Invalid bearer token:  401
No bearer token:       401
```

### Dislike exclusion

A temporary dislike was written for `met_437683`.

Observed result:

```text
Top artwork ID:       met_437680
Disliked ID returned: false
```

This confirms that disliked artworks are removed before ranking.

### Image delivery samples

Three catalog image URLs were checked with `HEAD` and the application User-Agent:

```text
200 image/jpeg
200 image/jpeg
200 image/jpeg
```

No R2 object was created, modified, or deleted.

## 8. APK Build and Installation

### Build command

```powershell
cd C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste\app
flutter build apk --debug `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

### Result

```text
SUCCESS
APK: app/build/app/outputs/flutter-apk/app-debug.apk
Size: 239,874,953 bytes (228.8 MB)
Built: 2026-12-01 18:47:06
```

### Installation

```text
adb install -r app-debug.apk
Success
```

The launcher also installed and launched the APK on the connected Xiaomi.

### Presentation launcher

`present.ps1` was executed with the Emulators and FastAPI already running. It detected the existing services, installed the current APK, configured ADB reverse, and launched the app:

```text
Starting ArtTaste classroom demo...
Auth Emulator already running; using existing process.
FastAPI already running; using existing process.
Installing latest debug APK...
ArtTaste is ready.
EXIT 0
```

No Emulator data was reset or recreated.

## 9. Physical-Device Verification

Verified on the connected Xiaomi:

- Discover header contains one **My ArtTaste** profile icon.
- Old header actions are absent.
- Profile screen opens.
- Email and profile header render.
- ArtTaste Identity renders from current preferences.
- Current demo identity was **The Nature Seeker**.
- Preference summaries showed Painting and the selected Nature/Landscape themes.
- Collection counts rendered (`1 saved · 2 liked`).
- No acceptance issue was observed in the profile layout.
- The demo session was not signed out during physical verification.

Not performed physically in the final pass:

- Fresh registration and logout, because the existing demo session was intentionally preserved. These flows are covered by Flutter widget/unit tests.
- A new onboarding run, because the demo account is already onboarded. Onboarding and image rendering were verified in the preceding Phase 6.4 physical check and remain covered by tests.

## 10. Rules-Test and Integration Safety

- The live demo Emulator was never cleared.
- The rules test used a separate port and project context.
- The temporary integration account and its Firestore documents were deleted.
- Final state:

```text
Auth users:       1 existing demo account
Artworks:       132
Artists:         33
Users:            1
```

- No production Firebase, R2, secret, or deployment operation was performed.

## 11. Final Test Summary

| Check | Result | Environment |
|---|---|---|
| Flutter tests | 139 passed | Mock/fixture/widget |
| Flutter analyze | Clean | Static |
| Backend tests | 65 passed | Mock/unit |
| Data tests | 135 passed | Mock/fixture |
| Firestore rules tests | 43 passed | Isolated emulator 8081 |
| API health | 200 | Live local FastAPI |
| Authenticated recommendations | 200, correct top match | Local Emulator + FastAPI |
| Invalid token | 401 | Local Emulator + FastAPI |
| Missing token | 401 | Local Emulator + FastAPI |
| Dislike exclusion | Passed | Local Emulator + FastAPI |
| Image HEAD samples | 3 × 200 image/jpeg | R2/delivery URLs |
| Debug APK build | Success | Flutter/Android |
| Physical profile/feed | Verified | Xiaomi |

## 12. Unresolved or Manual Checks

- A complete new-user registration/logout presentation run was not repeated in the final pass to preserve the demo session.
- A physical fresh-onboarding run was not repeated in the final pass.
- All 132 artwork delivery URLs were not individually audited; three representative images were checked.
- The application remains a local demonstration requiring the laptop services and USB/ADB reverse. It is not independently runnable on another phone.
- Default `npm run test:rules` requires port 8080; when the demo is running, the isolated-port procedure above is required.
