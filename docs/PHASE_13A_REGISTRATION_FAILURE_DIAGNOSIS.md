# Phase 13A — Registration Failure Diagnosis

**Date:** 5 December 2026  
**Mode:** Read-only diagnosis  
**Verdict:** **BLOCKED** — exact Auth exception code is not available, but the failure environment is identified

---

## 1. Executive Summary

The production-configured APK was built successfully, but it was **not the APK installed on the phone**.

Device evidence:

```text
Installed package lastUpdateTime: 2026-12-03 16:35:40
Production APK build time:       2026-12-05 18:00:46
```

Runtime logs from the failed attempt show the installed app trying to connect to:

```text
127.0.0.1:8080  (Firebase Firestore Emulator)
```

with `ECONNREFUSED`, because local Firebase services are stopped.

The installed app is therefore an older **Emulator-configured build**, not the production Render/Firebase build. The registration attempt is failing against stopped local emulator services.

The exact Firebase Auth exception code was not logged. The UI replaces unknown Auth exceptions with:

```text
Something went wrong. Please try again.
```

No code change should be made from this evidence alone. The immediate corrective action is to install the existing production APK after approval, not to rebuild or modify application code.

---

## 2. Files Inspected

- `app/lib/features/auth/presentation/sign_up_screen.dart`
- `app/lib/features/auth/application/registration_controller.dart`
- `app/lib/features/auth/application/auth_providers.dart`
- `app/lib/features/auth/data/auth_repository.dart`
- `app/lib/core/errors/auth_error_mapper.dart`
- `app/lib/core/errors/profile_failure.dart`
- `app/lib/features/profile/data/user_profile_repository.dart`
- `app/lib/features/profile/domain/user_profile.dart`
- `app/lib/core/config/app_config.dart`
- `app/lib/core/config/firebase_bootstrap.dart`
- `app/lib/core/config/firebase_emulator_config.dart`
- `app/lib/main.dart`
- `app/lib/firebase_options.dart` (project ID only)
- Installed Android package metadata and Logcat
- Existing production APK file metadata

---

## 3. Registration Call Chain

```text
SignUpScreen._submit
  → RegistrationController.register
    → AuthRepository.signUp (createUserWithEmailAndPassword)
    → UserProfileRepository.createProfile (Firestore transaction)
```

If Auth creation succeeds but profile creation fails:

- `RegistrationController` calls `_cleanupFailedRegistration`.
- It first attempts `deleteCurrentUser()`.
- If deletion fails, it attempts `signOut()`.
- The UI receives a `ProfileFailure` with a specific profile message.

If Auth creation itself fails:

- `RegistrationController` wraps the error as `AuthFailure(mapAuthError(error))`.
- `SignUpScreen._errorMessage` displays that message.
- Unknown Auth error codes fall back to `Something went wrong. Please try again.`

The observed generic message is therefore consistent with an **Auth-stage failure whose code is not mapped by `authErrorMessage`**.

---

## 4. Why the Actual Error Code Is Missing

`authErrorMessage` maps known codes:

- `invalid-email`
- `user-disabled`
- `user-not-found`
- `wrong-password`
- `invalid-credential`
- `email-already-in-use`
- `weak-password`
- `operation-not-allowed`
- `too-many-requests`
- `network-request-failed`
- `requires-recent-login`

Any other code returns the generic text.

The app does not log the underlying `FirebaseAuthException.code` before mapping. Logcat from the failed attempt contains Firestore emulator connection failures but no logged Auth exception code.

Therefore the exact Auth code cannot be confirmed from the available logs. It is **not safe to claim a production Auth configuration failure** from the current evidence.

---

## 5. Critical Runtime Evidence

### Installed build vs production build

```text
Installed package:  versionName 1.0.0
lastUpdateTime:     2026-12-03 16:35:40

Production APK:     app-debug.apk
build timestamp:    2026-12-05 18:00:46
```

The installed APK is two days older than the production build.

### Firestore endpoint

Logcat from the failed attempt:

```text
W/Firestore: Stream closed with status: UNAVAILABLE
cause=java.net.ConnectException: failed to connect to /127.0.0.1 (port 8080)
connect failed: ECONNREFUSED
```

Port 8080 is the **local Firestore Emulator**, which is stopped.

This proves the installed app is using Emulator configuration, not the production Firebase project.

### Auth path

With `USE_FIREBASE_EMULATOR=true`, the same installed build also routes Firebase Auth to the local Auth Emulator (`127.0.0.1:9099`). That service is also stopped.

The most likely failing step is therefore **Firebase Auth user creation**, before profile creation is reached:

1. App attempts local Auth emulator sign-up.
2. Auth emulator is stopped.
3. Firebase Auth throws an unmapped error.
4. UI displays the generic fallback.

This is a likely sequence, not a confirmed exception code.

---

## 6. Profile Creation and Cleanup

The Firestore profile creation code itself is structurally correct:

- Uses `users/{uid}`.
- Runs in a transaction.
- If the document already exists, it returns without overwriting.
- Creates initial profile fields and server timestamps.
- Maps permission failures to a profile-specific message.

If Auth succeeds and profile creation fails, cleanup attempts to delete the Auth user, then sign out, and reports a profile-specific message. That would not ordinarily produce the generic “Something went wrong” text.

No production profile was created or modified by this diagnosis.

---

## 7. Partial Auth Account Possibility

- If the local Auth Emulator was stopped, no account was created anywhere.
- If the local Auth Emulator was running but Firestore was not, an **Emulator-local** Auth user may have been created; cleanup may have deleted it or signed it out.
- The installed app is Emulator-configured, so it is not evidence of a production Auth account.
- No production Auth users were inspected or created in this phase.

**No confirmed production partial account exists from the failed attempt.**

---

## 8. Whether the Generic UI Message Hides a Specific Exception

**Yes.**

`authErrorMessage` returns the generic fallback for any unmapped code. The actual code is not logged by the application.

The generic message hides:

- The exact `FirebaseAuthException.code`
- Whether it was `network-request-failed`, `internal-error`, `unknown`, or another code
- Whether Auth creation succeeded before a later profile failure

The current logs do not contain enough information to distinguish those cases.

---

## 9. Root Cause

### Confirmed environmental cause

The phone is running an older Emulator-configured APK, not the production APK. The app is attempting Firestore/Auth against stopped local emulator services.

### Likely failing stage

Firebase Auth user creation against the stopped local Auth emulator.

### Not confirmed

The exact Firebase Auth exception code.

### Minimal correction

**Install the already-built production APK** after approval:

```text
C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste\app\build\app\outputs\flutter-apk\app-debug.apk
```

SHA-256:

```text
31BD825778D3EC4DEB86895C9AE17C85495B79D0CE90C95415C2AD98C6DFED19
```

The production APK was built with:

```text
APP_ENV=production
USE_FIREBASE_EMULATOR=false
API_BASE_URL=https://arttaste-recommendation-trial.onrender.com
RECOMMENDATION_TIMEOUT_SECONDS=90
```

Do not rebuild or install without approval. No source fix is justified yet because the current installed build is not the one under test.

---

## 10. Additional Evidence Needed If Installing the Production APK Still Fails

If the production APK also fails registration, capture:

1. The exact `FirebaseAuthException.code`.
2. Whether `createUserWithEmailAndPassword` succeeded.
3. Whether `users/{uid}` profile creation failed.
4. The Firestore error code for profile creation.
5. Whether cleanup deleted the Auth user or only signed out.
6. Production Auth email/password provider status.

Do not create users or write documents to obtain this evidence. A temporary diagnostic log or debug-only error display would be the minimal next step, subject to approval.

---

## 11. Verdict

**BLOCKED.**

- The failure environment is confirmed: installed app is an older Emulator-configured build.
- The most likely failing step is Auth creation against the stopped local Auth emulator.
- The exact exception code is **not available** and the generic UI message hides it.
- No production account or document was created or modified.
- No APK was rebuilt or installed.
- No source, Firebase, Firestore, Render, R2, or billing configuration was changed.

The next action should be approval to install the existing production APK, then a single controlled registration test with error-code capture if it still fails.
