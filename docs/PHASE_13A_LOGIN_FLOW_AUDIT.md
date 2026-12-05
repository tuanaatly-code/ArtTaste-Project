# Phase 13A — Production Login Flow Audit

**Date:** 5 December 2026  
**Project:** `arttaste-5f8bc`  
**Render:** `https://arttaste-recommendation-trial.onrender.com`  
**Scope:** Read-only code/configuration audit; no production actions

---

## 1. Executive Summary

Signing in itself performs **no Firestore writes**. However, a Firebase Console-created Auth user normally has **no `users/{uid}` Firestore profile**.

The app does **not** auto-create a profile on login. With a missing profile:

- Router sends the user to `/onboarding`.
- Onboarding completion calls **`update`** on `users/{uid}`.
- An `update` cannot create a missing document.
- The account therefore cannot reach the catalog/read-only screens, and cannot complete onboarding without a profile document existing.

The app can be tested read-only after login **only with an existing account whose production profile is already present and has `onboardingCompleted: true`**. No such approved account has been confirmed.

---

## 2. Files Inspected

- `app/lib/features/auth/data/auth_repository.dart`
- `app/lib/features/auth/application/auth_providers.dart`
- `app/lib/features/auth/application/registration_controller.dart`
- `app/lib/features/auth/presentation/sign_in_screen.dart`
- `app/lib/app/router.dart`
- `app/lib/app/app.dart`
- `app/lib/features/splash/presentation/splash_screen.dart`
- `app/lib/features/profile/application/user_profile_providers.dart`
- `app/lib/features/profile/data/user_profile_repository.dart`
- `app/lib/features/profile/domain/user_profile.dart`
- `app/lib/features/onboarding/application/onboarding_controller.dart`
- `app/lib/features/preferences/presentation/preferences_screen.dart`
- `app/lib/features/interactions/data/interaction_repository.dart`
- `app/lib/features/interactions/application/interaction_providers.dart`
- `app/lib/features/catalog/application/catalog_providers.dart`
- `app/lib/features/recommendations/application/recommendation_providers.dart`
- `app/lib/features/recommendations/data/recommendation_repository.dart`
- `app/lib/features/home/presentation/home_screen.dart`
- `app/lib/core/config/app_config.dart`
- `app/lib/firebase_options.dart` (project ID only)

---

## 3. Exact Login / Session Sequence

1. App starts at `/splash`.
2. `authStateProvider` subscribes to Firebase `authStateChanges()`.
3. Session restoration emits the current Firebase user.
4. Router reads `userProfileProvider`, which watches `users/{uid}`.
5. While the profile stream is loading, router stays on `/splash`.
6. If profile stream errors, router goes to `/profile-error`.
7. If profile is missing, `profileValue == null`; `onboardingCompleted` defaults to false, so router goes to `/onboarding`.
8. If profile exists and `onboardingCompleted == true`, router goes to `/`.
9. If profile exists but onboarding is false, router goes to `/onboarding`.
10. No Firestore write occurs during steps 1–9.

---

## 4. Console-Created Account Behavior

If an Auth user is created directly in Firebase Console:

- **Auth login:** can succeed if email/password is valid and enabled.
- **Firestore profile:** not created by Console.
- **App profile stream:** emits `null`.
- **Router:** redirects to `/onboarding`.
- **Onboarding completion:** `completeOnboarding` calls `users/{uid}.update(...)`.
- **Missing document:** the update cannot create it; the operation fails or leaves the UI in onboarding error state.
- **Catalog access:** cannot be reached through the normal router while onboarding is incomplete.

There is no `ensureProfile` or login-time `createProfile` call. `createProfile` is called **only** from the registration controller after `createUserWithEmailAndPassword`.

**Conclusion:** A Console-created account alone is not sufficient for read-only production testing.

---

## 5. All Possible Firestore Writes

| Trigger | Path / operation | Automatic? |
|---|---|---|
| Registration | Auth user creation, then `users/{uid}` create via transaction | Yes, after sign-up |
| Failed registration with profile-create failure | Auth user delete or sign-out cleanup | Yes, cleanup |
| Onboarding completion | `users/{uid}` update: `preferences`, `excludedTypes`, `onboardingCompleted`, `updatedAt` | Yes, when user taps finish |
| Preferences save | `users/{uid}` update: `preferences`, `excludedTypes`, `updatedAt` | User action |
| Profile design save | `users/{uid}` update: `profileDesign`, `updatedAt` | User action |
| Like/dislike | `users/{uid}/interactions/{artworkId}` create/update | User action |
| Save/unsave | `users/{uid}/interactions/{artworkId}` create/update | User action |
| Login | none | No Firestore write |
| Session restore | none | No Firestore write |
| Logout | Auth only | No Firestore write |
| Catalog/detail load | read only | No write |
| Recommendation request | read/network only | No Firestore write |
| Profile read | read only | No write |
| Saved/liked/disliked reads | read only | No write |

Interaction documents are **not created by simply loading the feed or watching interactions**; they are created only when like/dislike/save controls are used.

---

## 6. Catalog and Recommendation Read Paths

### Catalog

- `artworkCatalogProvider` watches auth.
- It reads `artworks` through `FirestoreArtworkRepository.watchArtworks()`.
- `artistCatalogProvider` reads `artists`.
- Artwork detail reads a single artwork and resolves the artist.
- No automatic writes.

### Recommendations

- `recommendationFeedProvider` watches auth.
- It obtains a Firebase ID token with `currentUser.getIdToken(forceRefresh)`.
- The request is sent as:

```http
GET https://arttaste-recommendation-trial.onrender.com/v1/recommendations?limit=20
Authorization: Bearer <Firebase-ID-token>
```

- A 401 triggers one forced token refresh and retry.
- No profile or interaction write occurs before/during the request.

---

## 7. Is Read-Only Production Testing Possible?

**Yes, but only with an existing complete production profile.**

Conditions:

- An approved production Auth account exists.
- Its `users/{uid}` profile exists.
- `onboardingCompleted == true`.

Once those conditions are met:

- Login/session restore performs no Firestore writes.
- Catalog, recommendation, artwork detail, profile read, and collection reads are reads.
- The user can avoid like/save/design/preferences actions to remain read-only.

**Current blocker:** no approved production account with a confirmed complete profile is available. A Console-created account without that profile will be sent to onboarding and cannot complete it because the profile does not exist.

---

## 8. Recommended Safe Test-Account Procedure

Do not create or use an account until explicitly approved.

### Preferred: app registration (creates profile correctly)

1. Approve creation of a dedicated disposable production test Auth user/profile.
2. In the app, use **Create account** with a dedicated test email/password.
3. Registration performs:
   - Firebase Auth user creation
   - `users/{uid}` profile creation
4. Complete onboarding; this writes preferences/excludedTypes/onboardingCompleted.
5. Then use read-only tests: login, catalog, feed, recommendations, detail, profile read.

This is not read-only during account setup; it is the normal app path that correctly satisfies the profile/onboarding rules.

### Console-created account

A Console-created Auth user is **not sufficient by itself**. Its missing profile cannot be created by onboarding, because onboarding updates an existing document. Creating the profile manually would require a separate approved production write path.

### Credentials

- Never place a password, ID token, refresh token, or private key in chat or source.
- Enter credentials directly on the device.
- No production user was created in this audit.

---

## 9. Production APK Configuration

Existing remote debug APK (not rebuilt or installed in this phase):

```text
C:\Users\tuana\Documents\deepseek-harness\default-workspace\arttaste\app\build\app\outputs\flutter-apk\app-debug.apk
```

- SHA-256: `31BD825778D3EC4DEB86895C9AE17C85495B79D0CE90C95415C2AD98C6DFED19`
- Built with:
  - `APP_ENV=production`
  - `USE_FIREBASE_EMULATOR=false`
  - `API_BASE_URL=https://arttaste-recommendation-trial.onrender.com`
  - `RECOMMENDATION_TIMEOUT_SECONDS=90`
- Production Firebase project in client config: `arttaste-5f8bc`
- Emulator mode defaults to false; remote build explicitly disables it.

No APK installation or physical test occurred.

---

## 10. Blockers and Risks

1. **No approved production test account/profile.**
2. **Console-created account has no automatic profile creation.**
3. **Onboarding requires an existing user document** for `update`.
4. **Profile/interaction write testing remains unauthorized.**
5. **Render authenticated recommendation test cannot proceed** without an approved token/account.
6. **Physical-device testing has not occurred.**

---

## 11. Verified Facts vs Assumptions

### Verified by code inspection

- Login performs no Firestore write.
- Router redirects missing/incomplete profile to onboarding.
- `createProfile` is called only by registration.
- Onboarding uses `update`, not create.
- Catalog/detail/profile reads are read-only.
- Review/recommendation request uses a Bearer Firebase ID token.
- APK build defines target Render/Render production and disable emulator mode.
- No production account was created or used.

### Assumption / unverified

- Whether an approved production account with a complete profile already exists. No account was inspected.
- Whether the current production profile document for any existing account is complete. No user document was read.
- Actual production login/feed behavior. Not tested.

---

## 12. Verdict

**Login flow audit: PASS for code-level safety.**  
**Read-only production testing: BLOCKED until an approved account with a complete profile exists or a profile-creation test is approved.**

No production Auth user, profile, interaction, document, rule, index, Render setting, R2 resource, or billing configuration was changed in this phase.
