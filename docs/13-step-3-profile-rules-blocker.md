# Step 3 — Firestore Profile Rules (Option A)

**Status: Option A approved. The local rules are updated and emulator-tested. They are not deployed. The Flutter profile repository is not implemented yet.**

This document records the original blocker and the approved resolution. The
current rules are in [`firebase/firestore.rules`](../firebase/firestore.rules);
the emulator tests are in
[`firebase/tests/firestore.rules.test.js`](../firebase/tests/firestore.rules.test.js).

## Resolution summary

- `displayName` and `onboardingCompleted` are no longer required for Step 3
  profile creation. They are deferred to onboarding.
- The create rule requires the exact Step 3 field set, owner UID, token email,
  empty preference arrays, empty `excludedTypes`, `schemaVersion: 1`, and
  server timestamps.
- The update rule allows only `preferences`, `excludedTypes`, and `updatedAt`;
  `uid`, `email`, `schemaVersion`, and `createdAt` are immutable.
- Emulator result: **27/27 rules tests passed**.
- Production deployment: **not performed**.

## Original blocker (historical)

## Requested profile schema

```text
users/{uid}
  uid: string
  email: string
  preferences: {
    movements: []
    artworkTypes: []
    colors: []
    themes: []
    periods: []
    version: 1
  }
  excludedTypes: []
  schemaVersion: 1
  createdAt: timestamp
  updatedAt: timestamp
```

## Current rule

`firebase/firestore.rules` currently requires:

```text
allow create: if isOwner(uid)
  && request.resource.data.displayName is string
  && request.resource.data.email is string
  && request.resource.data.createdAt == request.time
  && request.resource.data.onboardingCompleted is bool
  && request.resource.data.preferences is map
  && request.resource.data.excludedTypes is list;
```

The requested profile does **not** contain `displayName` or
`onboardingCompleted`, so a client-side create would be rejected with
`permission-denied`.

The database is also still using its initial production/default rules because
no rules have been deployed yet. That independently denies client writes.

## Schema conflict to resolve

The old data-model document and rules include:

- `displayName`
- `onboardingCompleted`

The Step 3 schema omits both. I need a decision:

### Option A — Follow the Step 3 schema exactly (recommended)

- Remove `displayName` and `onboardingCompleted` from the create rule.
- Add `uid`, `schemaVersion`, and `updatedAt` validation.
- Add `onboardingCompleted` in Step 4 through an update rule, when onboarding
  is implemented.
- Update the data-model document to match.

### Option B — Keep the old fields

- Add `displayName` and `onboardingCompleted: false` to the Step 3 profile.
- This changes the schema you specified and adds onboarding state early.

## Approved Step 3 create rule

The implemented rule is in `firebase/firestore.rules`. Its essential checks are:

```text
allow create: if isOwner(uid)
  && request.resource.data.keys().hasOnly([
    'uid', 'email', 'preferences', 'excludedTypes',
    'schemaVersion', 'createdAt', 'updatedAt'
  ])
  && request.resource.data.uid == uid
  && request.resource.data.email is string
  && request.resource.data.email == request.auth.token.email
  && emptyPreferences(request.resource.data.preferences)
  && request.resource.data.excludedTypes is list
  && request.resource.data.excludedTypes.size() == 0
  && request.resource.data.schemaVersion == 1
  && request.resource.data.createdAt == request.time
  && request.resource.data.updatedAt == request.time;
```

The update rule allows only `preferences`, `excludedTypes`, and `updatedAt`;
`uid`, `email`, `schemaVersion`, and `createdAt` remain immutable.

This rule is **not deployed** to the ArtTaste production project.

## Next implementation step

The rules work is complete and tested. After approval, the Flutter
implementation will:

1. Add `UserProfile` and `UserRepository`.
2. Create the profile only after successful `createUserWithEmailAndPassword`.
3. Use a Firestore transaction that checks `exists()` before creating, so an
   existing profile is never overwritten.
4. If the profile write fails, surface the error and do not treat registration
   as successful. Roll back the newly created Auth user where possible.
5. Never create a profile during normal sign-in.
6. Run `dart format`, `flutter analyze`, `flutter test`, and
   `flutter build apk --debug`.

## Manual action needed

No Console action is needed. The rules are prepared and emulator-tested; they
remain undeployed pending review and explicit approval.
