# Phase 16 — APK Signing Recovery Report

**Date:** 5 December 2026  
**Mode:** Read-only investigation plus a matching-key rebuild  
**Status:** **PASS — matching certificate verified; installation intentionally not performed**

---

## 1. Result

The exact keystore matching the installed app certificate **was available locally**.

```text
Installed app certificate:
5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B

Recovered APK certificate:
5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B
```

The final production APK was rebuilt with the matching key. No uninstall, data clear, device reset, or installation was performed.

---

## 2. Signing Investigation

### Current Gradle configuration

`app/android/app/build.gradle.kts` uses the default Android debug signing config:

```kotlin
signingConfig = signingConfigs.getByName("debug")
```

No project-specific `key.properties`, `.jks`, or release keystore configuration exists.

### Local keystores

| Path | Certificate SHA-256 |
|---|---|
| `tools/config/.android/debug.keystore` | `5893CF…B71B` — **matches installed app** |
| `tools/config/debug.keystore` | `F3222D…CE26` — previous build, mismatch |

Both are Android Debug certificates, but they were generated from different keys.

### APK artifacts

| APK | Certificate |
|---|---|
| Installed package (`base.apk`) | `5893CF…B71B` |
| `tools/tmp/installed-arttaste.apk` | `5893CF…B71B` |
| Previous Phase 15 APK | `F3222D…CE26` |
| Old release APK artifact | `5893CF…B71B` |
| New Phase 16 APK | **`5893CF…B71B`** |

The old private key is present in `tools/config/.android/debug.keystore`; it is a debug keystore, not a production secret. Its contents and password were not printed or copied into the report.

---

## 3. Rebuild

The build used the matching Android user home so Gradle selected the correct debug keystore:

```powershell
$env:ANDROID_USER_HOME = "tools/config/.android"
flutter build apk --debug `
  --dart-define=APP_ENV=production `
  --dart-define=USE_FIREBASE_EMULATOR=false `
  --dart-define=API_BASE_URL=https://arttaste-recommendation-trial.onrender.com `
  --dart-define=RECOMMENDATION_TIMEOUT_SECONDS=90
```

Result:

```text
Built build\app\outputs\flutter-apk\app-debug.apk
```

### Final APK

| Field | Value |
|---|---|
| Path | `app/build/app/outputs/flutter-apk/app-debug.apk` |
| Size | 172,676,459 bytes |
| Build time | 2026-12-05 20:20:54 |
| SHA-256 | `2F1F17BA0835F49E038E67410D0233B9D709AA5A8D1B352460E14A44367372EC` |
| Package | `com.arttaste.arttaste` |
| Version | 1.0.0 (versionCode 1) |
| Certificate | `5893CF…B71B` |
| App config | production, emulator false, Render URL, 90s timeout |

Certificate verification with `apksigner` confirmed a match with the installed app.

---

## 4. Why the Earlier Install Failed

The previous Phase 15 build selected `tools/config/debug.keystore` (`F3222D…`) instead of the older matching key (`5893CF…`). Android rejected the update because the signing certificates differed.

The installed APK and the new Phase 16 APK now share the same certificate, so a normal replacement install should be possible.

---

## 5. Safety State

- Existing app was **not uninstalled**.
- App data/cache was **not cleared**.
- Device settings were **not reset**.
- No app was installed in this phase.
- No Firebase/Firestore/Auth/Render/R2/billing change was made.
- No production user/profile/interaction write was made.
- No password, private-key content, or keystore content was exposed.
- Package name and application ID were not changed.

---

## 6. Next Step

Awaiting approval to run:

```text
adb install -r app/build/app/outputs/flutter-apk/app-debug.apk
```

Then perform the physical checks from Phase 15: existing session restore, theme visibility/persistence, AIC image rendering, imported catalog coverage, and authenticated recommendations.

---

## 7. Verdict

**PASS — matching signing key recovered and the final APK was rebuilt with the installed app certificate. Installation deferred for approval.**
