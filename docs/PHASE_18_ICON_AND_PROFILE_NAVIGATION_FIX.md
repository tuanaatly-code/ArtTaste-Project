# Phase 18 — Gallery Icon and Profile Navigation Fix

**Date:** 5 December 2026  
**Status:** Implemented and tested; APK rebuilt; not installed; **not committed or pushed**

---

## 1. Gallery Icon

### Source

The supplied image was inspected and preserved unchanged at:

```text
app/assets/branding/arttaste_gallery_icon_1254.png
```

Properties:

```text
1254 × 1254 px
RGB PNG
1,840,159 bytes
```

The previous branding source remains at `arttaste_icon_1254.png`; the new file is a separate preserved original rather than an overwrite.

### Generated assets

`scripts/generate_app_icon.py` now uses the gallery icon source and produces:

- Android legacy launcher icons:
  - mdpi 48, hdpi 72, xhdpi 96, xxhdpi 144, xxxhdpi 192
- Android adaptive foregrounds:
  - mdpi 108, hdpi 162, xhdpi 216, xxhdpi 324, xxxhdpi 432
- iOS app icon set
- 1024/512 branding previews and 432 adaptive preview

Adaptive foregrounds are centered with a 9% inset, keeping the museum illustration inside the launcher safe area. The adaptive background is the artwork’s cream field:

```text
#FCF2E6
```

The icon is recognizable at 192 px and retains the full illustration without adding a new design, text logo, or badge.

No unrelated screens or themes were changed.

---

## 2. Profile Design Navigation Bug

### Root cause

The profile design editor relied on `AppBar`’s automatic leading back button. That control is only guaranteed when the route is pushed onto a live Navigator stack. If the editor is entered or restored without a poppable stack, or if the route is rebuilt independently, no visible back control appears. The screen also had no explicit system-back handling and no Cancel action.

The design button uses `context.push('/profile/design')`, so normal navigation has a stack, but relying on implicit leading left the editor without a guaranteed escape path in direct/restored navigation.

### Fix

`profile_design_screen.dart` now has:

- Explicit leading `IconButton` with tooltip **Back to profile**.
- `automaticallyImplyLeading: false`, preventing the control from disappearing with stack changes.
- `PopScope` handling for Android/system back.
- `_leaveEditor()`:
  - pops the GoRouter stack when possible,
  - falls back to `Navigator.pop`,
  - otherwise routes explicitly to `/profile`.
- A visible **Cancel** action next to Save.
- Save still returns to `/profile` through the existing flow.
- No theme/profile logic was changed.

### Resulting behavior

| Action | Behavior |
|---|---|
| Profile → Design | Opens editor |
| Visible back | Returns to Profile |
| Android back | Returns to Profile |
| Cancel | Returns without saving |
| Save | Saves then returns to Profile |
| Reopen | Editor opens again with controls intact |

No new navigation architecture was introduced.

---

## 3. Regression Tests

Added to `app/test/features/profile/profile_design_screen_test.dart`:

- Profile → Design and visible back control
- Visible back → Profile
- System back → Profile
- Cancel → Profile without save
- Save → Profile
- Reopening after Save
- Existing design/theme/featured-work tests remain intact

Results:

```text
Flutter tests: 182 passed
Flutter analyze: No issues
```

---

## 4. APK

Production-configured rebuild:

```text
Path: app/build/app/outputs/flutter-apk/app-debug.apk
Size: 203,718,378 bytes
Build time: 2026-12-05 20:47:19
SHA-256: CB97AB03C134913B089DDE00EE2BF0AEAA689858089DE388317EFDECFA3DE84C
Package: com.arttaste.arttaste
Certificate: 5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B
```

Build defines:

```text
APP_ENV=production
USE_FIREBASE_EMULATOR=false
API_BASE_URL=https://arttaste-recommendation-trial.onrender.com
RECOMMENDATION_TIMEOUT_SECONDS=90
```

The certificate matches the installed app. The APK was **not installed** in this phase.

---

## 5. Safety

- No Firebase/Firestore/Auth/Render/R2 changes
- No production writes
- No uninstall/data clear
- No unrelated screens changed
- No commit or push

---

## 6. Verdict

**PASS at source/test/build level.** The icon is integrated and the profile editor has a guaranteed return path. Physical install/visual confirmation awaits approval.
