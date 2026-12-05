# ArtTaste Phase 6 — Full Health Check & Profile Template Fix

**Date:** 3 December 2026  
**Overall assessment:** Core flows work, the profile-template save defect is fixed, but the app is **not yet ready for the next deployment phase** because an unrelated post-login Firestore loading issue still requires Retry.

---

## 1. Overall Health Assessment

### Working

- App launch and existing session restoration.
- Login and logout with the local demo account.
- Existing-user onboarding bypass.
- Discover feed loading.
- For You recommendations.
- Hidden Gems empty state.
- New to ArtTaste section.
- Artwork detail navigation (after one transient Retry).
- Artwork image loading.
- Like and save actions.
- Saved collection screen.
- Profile load and collection counts.
- Profile Design route.
- Four templates verified on device; all five covered by widget tests.
- Accent selection.
- Profile design save and persistence.
- Back navigation.

### Not ready for deployment

A separate post-login issue reproduced:

- After logout and sign-in, the first Discover frame showed:
  - “Recommendations could not be loaded.”
  - “The artwork catalog could not be loaded.”
- Retry restored both.
- Opening artwork details once showed “This artwork could not be loaded.” Retry restored it.

The local Firebase emulator and FastAPI were healthy and FastAPI returned `200` for recommendations. This appears to be a transient client/provider error state after authentication churn, not a backend outage. It is not the profile-save bug and was not speculatively changed.

---

## 2. Profile Template Issue

### Reproduction

On the physical device with local Auth/Firestore/FastAPI running:

1. Open My ArtTaste.
2. Open Profile Design.
3. Select Vintage Museum and Cool.
4. Scroll down and tap Save.
5. Before the fix:
   - The save Snackbar appeared.
   - The app returned to Discover rather than My ArtTaste.
   - During the transition the app showed the global splash/loading state.
6. Reopening My ArtTaste showed the saved Vintage Museum/Cool design, proving the Firestore write succeeded.

### Root cause

There were two route-stack problems:

1. `ProfileDesignScreen._save` called `ref.invalidate(userProfileProvider)` immediately after the write.
2. That sets the profile provider to `AsyncLoading`.
3. The global router guard in `router.dart` has:
   ```dart
   if (profile.isLoading) {
     return location == '/splash' ? null : '/splash';
   }
   ```
4. The open `/profile/design` route was replaced by `/splash`, which is the loading screen users saw.
5. The profile screen was also being left by `Navigator.of(context).pop()`, which did not reliably update the GoRouter page stack. The app could end at Discover instead of the profile.

The Firestore write itself was **not hanging** and was **not rejected**.

### Fix

In `profile_design_screen.dart`:

- Removed `ref.invalidate(userProfileProvider)`.
  - The profile is already a live Firestore stream, so it receives the saved value naturally.
- Replaced `Navigator.of(context).pop()` with the GoRouter-aware:
  ```dart
  if (context.canPop()) {
    context.pop();
  }
  ```
- Kept the existing error catch and added/kept explicit failure UI.

No timeout was added and no loading indicator was merely hidden.

### Verification after fix

On the physical device:

- Save returned directly to My ArtTaste.
- The profile immediately showed the selected template.
- No splash/loading detour occurred.
- Reopening the profile retained the template and accent.
- Firestore contained:
  ```json
  profileDesign: {
    "templateId": "minimal_gallery",
    "accentId": "warm",
    "featuredArtworkIds": ["met_436657"]
  }
  ```

A deliberate save-failure test also confirms the spinner stops and the error message appears.

---

## 3. User Journey Results

### Authentication

| Check | Result |
|---|---|
| App opens | Pass |
| Existing session restored | Pass |
| Logout | Pass |
| Login with existing demo account | Pass |
| Auth state after navigation | Pass |
| First post-login Discover load | **Fail then Retry pass** |

On logout, Profile showed the sign-in screen. Login succeeded. The first Discover load after login showed catalog/recommendation errors; Retry loaded the feed.

### Onboarding

- Existing demo profile loaded as onboarding-complete.
- The app did **not** send the existing user through onboarding again.
- A brand-new-account onboarding run was **not** performed to avoid creating/resetting demo data.

### Discover and Recommendations

- Discover opened.
- For You loaded actual artworks.
- Sponsored demo card remained first.
- Organic recommendations loaded after Retry following login.
- Hidden Gems rendered its empty state:
  > No hidden gems yet. Add a few preferences or explore the other sections.
- New to ArtTaste loaded.
- Several feed pages scrolled successfully.
- Pagination near the end of the catalog was not exhaustively tested.
- Artwork details initially failed once after login, then loaded after Retry.

### Artwork Interactions

- Like and Save controls responded on the device.
- Save changed to Unsave after tapping.
- Liked/saved state was reflected.
- Saved collection opened and showed **2 saved works**.
- Unsaved action was visible but was not executed on device, to avoid deleting an existing saved item.
- Dislike was not executed on device; automated interaction tests cover it.
- No interaction errors were visible during the tested like/save actions.

### My ArtTaste

| Check | Result |
|---|---|
| Profile loads | Pass |
| Collection counts | Pass — 2 saved / 3 liked observed |
| Profile Design opens | Pass |
| Minimal Gallery | Pass, saved and rendered |
| Art Journal | Pass, saved and rendered |
| Vintage Museum | Pass, saved and rendered |
| Modern Curator | Pass, saved and rendered |
| Colorful Scrapbook | Automated test only; not individually saved on device |
| Accent Warm/Cool/Dark | Pass |
| Featured artwork display | Pass |
| Design save returns to profile | Pass after fix |
| Design persistence after reopen | Pass |
| Preferences editor | Not exercised on device |
| Logout | Pass |

### Artwork Images

- Feed images loaded.
- Detail image loaded after Retry.
- Portrait/landscape artwork cards rendered without visible distortion.
- Phase 2 image cache/decode configuration remains in place.
- All image error-state variants were not individually forced.

### Navigation

- Profile button opens My ArtTaste.
- Profile Design route opens.
- Design Save returns to My ArtTaste.
- Back from Profile Design returns to My ArtTaste.
- Back from profile returns to Discover.
- Artwork detail opens and Back returns to the feed after Retry.
- Saved Collection opens from Profile.
- No blank route was observed after the fix.

---

## 4. Actual Android Device Testing

- Device: `24117RN76O`, Android SDK 36.
- Package: `com.arttaste.arttaste`, version 1.0.0.
- Local Firebase Auth/Firestore emulators running on `9099` / `8080`.
- FastAPI running on `8000`.
- ADB reverse forwarded all three ports.
- Debug APK built and installed after the fix.
- Tests were performed by direct device interaction and `uiautomator`/screenshots, not only widget tests.

### Evidence

- Backend log:
  ```text
  GET /v1/recommendations?limit=20 HTTP/1.1 200 OK
  ```
- Firebase emulator:
  ```text
  All emulators ready!
  Authentication 127.0.0.1:9099
  Firestore 127.0.0.1:8080
  ```
- Profile save after fix returned to My ArtTaste and persisted.
- No `FATAL EXCEPTION` was found in app logcat during the tested profile save.
- No permission-denied error was observed for the successful profile write.

### Not Performed

- New-account onboarding.
- Dislike and unsave destructive interaction checks on device.
- Full pagination-to-end test.
- Every image error mode.
- Colorful Scrapbook saved individually on device.
- Preferences editor save on device.
- iOS device/build testing.

These are reported as untested rather than assumed passing.

---

## 5. Test Suites

```text
Flutter tests:       161 passed
Backend tests:        67 passed
Data tests:          135 passed
Firestore rules:      46 passed
Flutter analyze:     No issues found
Debug APK build:     SUCCESS
```

Comparison:

- Flutter: 159 → **161** (two new regression tests; no decrease).
- Backend: **67**, unchanged.
- Data: **135**, unchanged.
- Rules: **46**, unchanged.

New tests:

- Saving a design does not put `userProfileProvider` into loading (regression for the router/splash detour).
- A save failure stops the saving state and displays the error message.

---

## 6. Files Changed

- [profile_design_screen.dart](arttaste/app/lib/features/profile/presentation/profile_design_screen.dart)
  - Removed the profile-provider invalidation.
  - Used GoRouter `context.pop()` for the return path.
- [profile_design_screen_test.dart](arttaste/app/test/features/profile/profile_design_screen_test.dart)
  - Added the loading-state regression test.
  - Added the failure-state test.
- [PHASE_6_HEALTH_CHECK_REPORT.md](arttaste/docs/PHASE_6_HEALTH_CHECK_REPORT.md)

No changes to Firebase production configuration, Firestore rules, backend, R2, Render, app icon, onboarding, or discovery features.

---

## 7. Remaining Bugs and Limitations

1. **Post-login transient Firestore/provider errors** — catalog/recommendations and one artwork detail failed on first load after logout/login, then succeeded via Retry. Root cause is not yet proven; likely provider error state across auth transition. This should be investigated before deployment.
2. **Device test coverage gaps** — new-user onboarding, dislike, unsave, full pagination, all five templates individually on device, and preferences save were not exercised.
3. The local demo data was not reset or deleted. Testing added interaction state (observed counts: 2 saved / 3 liked).
4. No iOS build verification.
5. Automated tests are not a substitute for the untested journeys above.

---

## 8. Deployment Readiness

**Not ready for the next deployment phase yet.**

The profile-template loading bug is fixed and verified on the physical device, with the design persisted. However, the reproducible post-login catalog/recommendation and detail-loading failures still require Retry. That should be explained or fixed before treating the app as deployment-ready.

The local demo remains operational and no Render deployment was attempted.
