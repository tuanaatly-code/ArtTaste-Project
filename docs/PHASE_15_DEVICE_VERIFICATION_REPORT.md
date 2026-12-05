# Phase 15 — Device Verification Report

**Date:** 5 December 2026  
**Status:** **BLOCKED — APK signing conflict**

---

## 1. Device

- Exactly one physical Android device connected.
- Device identifier intentionally omitted.
- Existing package: `com.arttaste.arttaste`
- No uninstall, data clear, or device reset was performed.

---

## 2. Install Attempt

```powershell
adb install -r app/build/app/outputs/flutter-apk/app-debug.apk
```

Result:

```text
INSTALL_FAILED_UPDATE_INCOMPATIBLE:
Existing package com.arttaste.arttaste signatures do not match newer version
```

### Signing fingerprints

```text
Installed APK:
5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B

New APK:
F3222DBF899BCB6DA246F3C7B72B86DA3424B50A9F0176249292AB67B251CE26
```

Both are Android Debug certificates, but they are different debug keys.

The new APK cannot replace the installed APK without:

- signing with the installed certificate’s matching key, or
- an authorized uninstall/data reset, or
- installation on another device/emulator.

---

## 3. State Preserved

- Existing app was not uninstalled.
- Existing app data/cache was not cleared.
- Existing session/data remains intact.
- No account was created, deleted, or modified.
- No interaction was created.
- No production profile write was made.

The existing installed app is the older build. It does **not** contain the new AIC header, stronger theme palettes, availability filtering, or the new APK code.

---

## 4. Checks Blocked

| Check | Status |
|---|---|
| New APK launches | Blocked — not installed |
| Existing session restoration in new build | Blocked |
| Theme changes visibly distinct in new build | Blocked |
| Theme persistence after restart in new build | Blocked |
| AIC images render in app | Blocked |
| Newly imported works appear in new feed | Blocked |
| Authenticated recommendation request from new APK | Blocked |
| No endless loading/error in new build | Blocked |

The existing old app can still launch, but that would not verify this task's source changes.

---

## 5. What Is Verified

- Final APK builds successfully.
- Package ID: `com.arttaste.arttaste`.
- Production build defines are present in the build command.
- AIC header selection is unit-tested.
- Theme palette distinctness and contrast are unit-tested.
- Catalog import is production-verified at 144 artworks / 49 artists.

Build details:

```text
Path: app/build/app/outputs/flutter-apk/app-debug.apk
Size: 172,676,459 bytes
SHA-256: A210BDBA1CEDA7C0D8B58C99410E8503789BF5A636E49F7170CC1E42912415F2
Build time: 2026-12-05 20:15:30
```

---

## 6. Resolution Required

To complete device verification, choose one:

1. **Preferred:** provide the debug/release keystore matching certificate `5893CF...` and rebuild/sign.
2. Authorize a full uninstall of the existing app, accepting loss of its local session/data, then install fresh.
3. Verify the APK on a separate physical device or emulator with no signing conflict.

No resolution was attempted automatically. Installation remains blocked.

---

## 7. Verdict

**BLOCKED — physical installation and final device checks cannot proceed until the signing-key conflict is resolved.**
