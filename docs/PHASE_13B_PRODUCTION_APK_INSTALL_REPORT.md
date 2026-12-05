# Phase 13B — Production APK Install Report

**Date:** 5 December 2026  
**Status:** **INSTALLED AND LAUNCHED — no account operation performed**

---

## 1. APK Verification

Exact path:

```text
C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste\app\build\app\outputs\flutter-apk\app-debug.apk
```

| Check | Result |
|---|---|
| APK exists | PASS |
| Size | 239,919,020 bytes |
| SHA-256 | `31BD825778D3EC4DEB86895C9AE17C85495B79D0CE90C95415C2AD98C6DFED19` |
| Expected SHA-256 | `31BD825778D3EC4DEB86895C9AE17C85495B79D0CE90C95415C2AD98C6DFED19` |
| Match | **PASS** |
| Package | `com.arttaste.arttaste` |
| Version | 1.0.0 (versionCode 1) |
| Target SDK | 36 |

The APK was **not rebuilt**.

---

## 2. Device Check

- Connected physical devices: **1**
- Target identity was unambiguous.
- No other device was connected.
- Device serial is intentionally omitted.

---

## 3. Installation

Command used:

```powershell
adb install -r <verified-apk>
```

Result:

```text
Performing Streamed Install
Success
```

| Item | Value |
|---|---|
| Installation result | PASS |
| Existing app uninstalled | No |
| App data/cache cleared | No |
| Replacement installation | Yes |
| First install time (preserved) | 2026-11-17 19:32:53 |
| Previous update time | 2026-12-03 16:35:40 |
| New update time | **2026-12-05 19:14:41** |

The update time is newer than the previous installation.

---

## 4. Launch Verification

Launch command:

```powershell
adb shell am start -n com.arttaste.arttaste/.MainActivity
```

Result:

- App process started successfully.
- Current PID was present.
- App opened to the sign-in screen.
- No immediate crash occurred.
- No registration or login was attempted.

Startup configuration log:

```text
MMC_CONFIG emulator=false host=10.0.2.2 api=https://arttaste-recommendation-trial.onrender.com
Firebase initialized: [DEFAULT]
```

This confirms the newly installed build is using:

- Emulator mode: **false**
- Remote API: production Render URL
- Firebase: production initialization

No requests to `127.0.0.1:8080` or `127.0.0.1:9099` appeared in the current launch logs.

### Log notes

- No current-process `E/flutter` exception.
- No current-process `FATAL EXCEPTION`.
- One old `FATAL EXCEPTION` line in the log buffer is dated **2026-12-04 03:50**, before this installation, and is unrelated to the current process.

A screenshot captured the sign-in screen after launch; no account UI action was taken.

---

## 5. Boundary Confirmation

- No account registration
- No login
- No Auth user created
- No production profile or interaction written
- No production Firestore document written
- No Firebase rules/indexes changed
- No source code changed
- No APK rebuilt
- No Render, R2, billing, or environment change
- No credentials, tokens, API keys, or service-account values exposed

---

## 6. Result

**PASS — production APK installed and launched successfully.**

The device now runs the production-configured build, but no authentication or production data operation has been performed. Further testing must wait for explicit authorization.

Report: [PHASE_13B_PRODUCTION_APK_INSTALL_REPORT.md](PHASE_13B_PRODUCTION_APK_INSTALL_REPORT.md)
