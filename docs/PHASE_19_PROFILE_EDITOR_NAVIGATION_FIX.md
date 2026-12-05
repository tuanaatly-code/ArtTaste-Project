# Phase 19 — Profile Design Editor Navigation Fix

**Date:** 5 December 2026  
**Mode:** Source fix and local verification  
**Status:** **PASS locally; not committed or pushed**

---

## 1. Root Cause

The profile design editor had two navigation states:

1. A normal editor state with an explicit AppBar back control.
2. An initial loading state that returned a bare `Scaffold` with only a centered `CircularProgressIndicator`.

The loading state had **no AppBar and no back control**. If the profile stream was delayed, which can occur during a cold Firestore read or a slow session restoration, the user could enter Profile Design and be left on a loading screen with no visible or system navigation path back. The existing `PopScope` was also only on the loaded editor scaffold.

The issue was therefore not merely visual. It was a genuine navigation dead-end during the editor’s loading phase.

A second regression gap was test coverage: existing tests verified navigation after the profile had loaded, but not while it was loading or after choosing a new template.

---

## 2. Fix

File changed:

- `app/lib/features/profile/presentation/profile_design_screen.dart`

The loading state now uses the same explicit navigation contract as the loaded editor:

- AppBar with the title **Profile Design**
- Always-visible leading button with tooltip **Back to profile**
- `automaticallyImplyLeading: false`
- `_leaveEditor()` fallback:
  - pop the GoRouter stack when possible,
  - otherwise pop a Navigator route,
  - otherwise route explicitly to `/profile`.

The loaded editor retains:

- Explicit back button
- Android/system back through `PopScope`
- Cancel without saving
- Save then return to Profile
- Reopening after Save

No navigation architecture, theme behavior, profile data model, or unrelated screens were changed.

---

## 3. Exact Behavior After Fix

| State/action | Behavior |
|---|---|
| Profile → Design | Editor opens |
| Profile data still loading | Editor shows AppBar and **Back to profile** |
| Visible back during loading | Returns to Profile |
| Profile → Design, loaded | Editor opens |
| Visible back | Returns to Profile |
| Android/system back | Returns to Profile |
| Cancel | Returns without saving |
| Save | Saves and returns to Profile |
| Choose a new template/accent | Back remains visible |
| Reopen after Save | Editor opens with controls intact |

No bottom navigation exists in this screen/flow; the editor is a pushed route and does not introduce a new shell or navigation stack.

---

## 4. Regression Tests Added

Tests added to `app/test/features/profile/profile_design_screen_test.dart`:

- **Back remains available while profile data loads**
- **Back remains after choosing a new design**
- Profile → Design visible back
- Visible back → Profile
- Android/system back → Profile
- Cancel → Profile without save
- Save → Profile
- Reopen after Save

Existing design/theme/featured-work tests remain intact.

### Test results

```text
Profile design test file: 14 passed
Full Flutter suite:       184 passed
Flutter analyze:          No issues
```

---

## 5. APK Build

A new production-configured APK was built locally:

```text
Path:      app/build/app/outputs/flutter-apk/app-debug.apk
Size:      203,718,331 bytes
Built:     2026-12-05 21:12:09
SHA-256:   F4FE08C617D0DD99B7BE4780DE192BFFF8863765908B910514438BF913957D23
Package:   com.arttaste.arttaste
Certificate: 5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B
```

Build configuration:

```text
APP_ENV=production
USE_FIREBASE_EMULATOR=false
API_BASE_URL=https://arttaste-recommendation-trial.onrender.com
RECOMMENDATION_TIMEOUT_SECONDS=90
```

The APK was **not installed**.

---

## 6. Safety

- No Firebase/Firestore/Auth changes
- No Render/R2/billing changes
- No production data or profile changes
- No uninstall or data clear
- No commit or push
- No unrelated screens or navigation changed

---

## 7. Verdict

**PASS locally.** The loading-state navigation dead-end is fixed, all profile design tests and the full Flutter suite pass, analysis is clean, and a matching-certificate APK has been built. Installation and physical confirmation remain pending.
