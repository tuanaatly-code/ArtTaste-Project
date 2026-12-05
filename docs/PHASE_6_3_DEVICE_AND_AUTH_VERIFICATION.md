# ArtTaste Phase 6.3 — Device Verification & Authentication Fix

**Date:** 3 December 2026  
**Scope:** Remaining physical-device checks, authentication/provider root cause, regression coverage  
**Deployment:** Not attempted

---

## 1. Results Summary

- All **25 profile template/accent combinations** were exercised and saved on the physical Android device.
- The post-login failure was reproduced, traced to missing auth dependencies in catalog/detail providers, and fixed.
- After the fix, first Discover and first artwork-detail loads succeeded without Retry.
- Registration, onboarding, password visibility, dislike, unsave, featured removal, and preferences save were exercised.
- A second backend bug was found through new-account onboarding and fixed.
- Demo profile, preferences, and interactions were restored exactly.
- One interaction remains not tested: image error/retry behavior.
- The test account remains in the emulator, since deleting it was outside the data-preservation rules.

---

## 2. Physical 25-Combination Matrix

Each combination was selected and saved on the device. Each save was checked against the Firestore profile document and captured as a screenshot.

| Template | Warm | Cool | Pastel | Dark | Neutral |
|---|---|---|---|---|---|
| Minimal Gallery | PASS | PASS | PASS | PASS | PASS |
| Art Journal | PASS | PASS | PASS | PASS | PASS |
| Vintage Museum | PASS | PASS | PASS | PASS | PASS |
| Colorful Scrapbook | PASS | PASS | PASS | PASS | PASS |
| Modern Curator | PASS | PASS | PASS | PASS | PASS |

- **25/25 physical PASS.**
- 25 screenshots were captured and reviewed in a 5 × 5 contact sheet.
- No screen was blank, unexpectedly scrolled, or showed a visible overflow marker.
- No `RenderFlex overflow` appeared in Logcat during the sweep.
- Design buttons and labels were readable for every palette.
- Scrapbook light palettes used dark foregrounds; dark palettes used light foregrounds.

Original design restored exactly:

```json
{
  "templateId": "modern_curator",
  "accentId": "neutral",
  "featuredArtworkIds": ["met_436657", "met_436659", "met_437683"]
}
```

---

## 3. Previously Untested Interactions

| Interaction | Result |
|---|---|
| Password visibility toggle | PASS — password became visible |
| Logout | PASS |
| Login with demo account | PASS |
| Registration | PASS — safe test account created |
| New-account onboarding | PASS — all 6 steps completed |
| First Discover after new-account onboarding | Initially FAIL due backend 500; PASS after backend fix |
| Dislike | PASS on the test account — card removed |
| Featured artwork removal | PASS — 3 → 2, restored |
| Featured artwork re-addition/order | PASS — exact 3 IDs restored |
| Unsave | PASS — 2 → 1 saved |
| Saved-state restoration | PASS — returned to 2 saved |
| Preferences save | PASS — Painting removed and saved |
| Preferences restoration | PASS — original painting/nature/landscape restored |
| End-of-feed pagination | PASS — terminal “You've reached the end of the collection.” displayed |
| Image load error + retry | **NOT TESTED** |

### Test account

A safe test account was created on the emulator for registration/onboarding/dislike testing. It is intentionally left in place because deleting user data is out of scope. The demo account data was separately restored and verified.

Test-account email is recorded only in local test artifacts, not in this report.

---

## 4. Authentication Issue — Root Cause

### Repro

Before the fix:

1. Sign out of the demo account.
2. Sign in again.
3. First Discover load showed catalog/recommendation errors.
4. Retry recovered.
5. Artwork detail could fail once after login; Retry recovered.

FastAPI returned `200` for successful requests; Firebase Auth/Firestore were healthy.

### Cause

The catalog/detail providers did not depend on authentication:

- `artworkCatalogProvider`
- `artistCatalogProvider`
- `artworkByIdProvider`
- `artistByIdProvider`

On an auth transition, cached error/old stream state from the previous session could survive instead of re-subscribing under the new session. The recommendation provider already watched auth, but the shared Discover error state was driven by the catalog failure, making recommendations appear unavailable.

### Fix

All four providers now watch `authStateProvider`:

- Signed out → empty list / null detail result.
- Signed in → fresh repository stream.
- Auth change → provider rebuilds and stale results are discarded.

No delays or hidden errors were added.

---

## 5. Additional Backend Bug Found

New-account onboarding exposed a backend 500:

```text
AttributeError: 'Artwork' object has no attribute 'artwork'
```

The fallback path iterated over `Artwork` objects but passed `candidate.artwork` to `_fallback_candidate`. Fixed to pass the artwork directly (`candidate`).

Regression test added:

```text
test_partial_positive_selection_falls_back_without_attribute_error
```

After restarting FastAPI, the new account's For You request returned `200` and rendered the fallback recommendations.

---

## 6. Before / After

| Scenario | Before | After |
|---|---|---|
| Demo login → Discover | Catalog/recommendation error; Retry required | Loads on first attempt |
| Login → artwork detail | Could fail once | Opens first attempt |
| Logout | Old providers could retain errors | Providers reset to empty/null |
| New account onboarding → Home | Backend 500 on fallback | Fallback feed loads |
| Profile design save | Splash/loading detour | Returns to profile |
| Profile design persistence | Saved but route state unreliable | Saved, returned, and persisted |

---

## 7. Regression Results

```text
Flutter tests:       164 passed
Backend tests:        68 passed
Data tests:          135 passed
Firestore rules:      46 passed
Flutter analyze:     No issues found
Debug APK build:     SUCCESS
```

Comparison:

- Flutter: 162 → **164** (+2 auth/provider regression tests).
- Backend: 67 → **68** (+1 fallback regression test).
- Data: **135**, unchanged.
- Rules: **46**, unchanged.
- No test count decreased.

New regression coverage:

- Catalog and detail providers reset across authentication changes.
- Catalog/detail return empty/null when signed out.
- Recommendations reload for a new authenticated session.
- Backend partial-positive fallback no longer raises `AttributeError`.
- Catalog screen/detail tests run with an authenticated provider.

---

## 8. Demo Data Restoration

Verified after all tests:

- Demo profile design: Modern Curator / Neutral / exact three featured IDs in original order.
- Preferences:
  - artworkTypes: `painting`
  - themes: `nature`, `landscape`
  - all other categories empty
  - version 1
- Interactions:
  - `met_436657`: like, saved true
  - `met_436659`: like, saved false
  - `met_437683`: like, saved true (`updatedAt` refreshed by unsave/restore)
  - `met_459054`: dislike, saved false
- No saved/liked/disliked content was deleted.
- No emulator reset.
- Auth users: **2** — demo plus the intentional safe test account.

---

## 9. Remaining NOT TESTED / Limitations

1. Image error and retry states were not forced.
2. A safe test account remains in the emulator; it was not deleted because deletion is outside the data rules.
3. The 25-combination physical sweep used coordinate-driven interaction because `uiautomator` returned a null accessibility root after a device reboot. Every save was independently verified through Firestore and screenshots.
4. Auth fix verified with demo logout/login, demo re-login, and test-account registration/login; no extended soak test.
5. iOS was not built or device-tested.

---

## 10. Deployment Readiness

**Not ready for deployment assessment yet.**

The profile matrix, profile-save regression, registration/onboarding, end-of-feed pagination, and post-login provider issue are resolved and verified. One required interaction check remains untested: image error/retry behavior.

No Render deployment, Firebase production change, R2 change, billing action, icon/branding change, commit, or push was performed.
