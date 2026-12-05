# Firebase configuration

## Files

- `firestore.rules` — draft security rules for users, catalog data, interactions, and sponsored content.
- `firestore.indexes.json` — composite indexes for Saved, recent interactions, and Explore queries.
- `firebase.json` — Firestore and emulator configuration.
- `.firebaserc.example` — project alias template.

## Local emulators

The Firebase CLI is installed locally at the repository root.

```powershell
# From the repository root
npm run emulators
```

Emulator ports:

- Auth: `9099`
- Firestore: `8080`
- Emulator UI: `4000`

The Flutter app will connect to the emulators through the Firebase SDK configuration; do not point production builds at emulator ports.

## Rules tests

The user-profile rules have an emulator test suite covering both permitted and
rejected operations.

```powershell
npm run test:rules
```

This starts the Firestore emulator, runs the rules tests, and shuts the emulator
down. It does not deploy anything.

Current rules result: **46 tests passed**.

## Project setup

1. Create or select a Firebase project.
2. Copy `.firebaserc.example` to `.firebaserc` and set the project ID.
3. Create an Android app with application ID `com.arttaste.arttaste`.
4. Create an iOS app with bundle ID `com.arttaste.arttaste`.
5. Enable Email/Password authentication.
6. Run `flutterfire configure` from `app/`.
7. Deploy rules and indexes only after emulator tests pass and the rules are approved.

## Security notes

- Clients can read only their own `users` and `interactions` documents.
- The `users/{uid}` create rule requires the exact profile schema, owner UID,
  token email, empty preference arrays, empty `excludedTypes`,
  `schemaVersion: 1`, `onboardingCompleted: false`, and server timestamps.
- The user update rule allows onboarding preference changes and a one-way
  `onboardingCompleted` transition from missing/false to true.
- The user update rule validates preference lists against the controlled
  vocabularies in `docs/02-data-model.md`; non-string, nested, and unknown
  values are rejected. `excludedTypes` is restricted to the artwork-type
  vocabulary.
- The vocabulary lists in `firestore.rules` must stay in sync with
  `docs/02-data-model.md` and `data/scripts/met_schema.py`. `preferences.version`
  exists so future taxonomy changes can be reviewed and deployed deliberately.
- Catalog collections are read-only for clients.
- Sponsored campaigns are readable only while `status == "active"`.
- Service-account credentials are server-only and must never be committed.
- The rules are a draft until tested against the emulator and approved for
  deployment.
