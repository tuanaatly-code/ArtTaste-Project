# Phase 11 — Final Firestore Rules Review

**Date:** 5 December 2026  
**Production project:** `arttaste-5f8bc`  
**Status:** Candidate reviewed and tested; **NOT DEPLOYED**

---

## 1. Files Inspected

- `firebase/firestore.rules`
- `firebase/tests/firestore.rules.test.js`
- `docs/PRODUCTION_RULES_DEPLOYMENT_DIFF.md`
- Flutter:
  - `app/lib/features/profile/data/user_profile_repository.dart`
  - `app/lib/features/profile/domain/user_profile.dart`
  - `app/lib/features/profile/domain/profile_design.dart`
  - `app/lib/features/profile/presentation/profile_design_screen.dart`
  - `app/lib/features/interactions/data/interaction_repository.dart`
  - `app/lib/features/interactions/domain/user_interaction.dart`
  - catalog repositories/providers and artwork detail
  - recommendation feed/sponsored local content
- Backend:
  - `services/recommendation/app/core/firebase.py`
  - `services/recommendation/app/repositories/profile_repository.py`
  - `services/recommendation/app/repositories/catalog_repository.py`
  - `services/recommendation/app/repositories/interaction_repository.py`
  - recommendation API/config
- Existing Emulator tests
- Production deployed rules and indexes (read-only)

---

## 2. Actual Firestore Paths and Operations

### Flutter client

| Path | Operations |
|---|---|
| `artworks/{artworkId}` | read catalog and detail; client writes prohibited |
| `artists/{artistId}` | read catalog and detail; client writes prohibited |
| `users/{uid}` | owner read/create/update |
| `users/{uid}/interactions/{artworkId}` | owner read/create/update |
| `sponsored_content/{campaignId}` | client currently uses local demo content, not a Firestore read |

### Backend

- Admin SDK full read of `artworks`
- Admin SDK read of `users/{uid}`
- Admin SDK read of `users/{uid}/interactions` filtered by `reaction`
- Admin SDK bypasses client rules; trusted backend access remains separate from client rules

---

## 3. Profile Fields and Transitions

### Profile creation

Client writes exactly:

```text
uid
email
preferences
excludedTypes
schemaVersion
onboardingCompleted
createdAt
updatedAt
```

Rules verify owner UID, token email, empty preferences, empty excluded types, schema version, incomplete onboarding, and server timestamps.

### Profile updates

Client writes only:

```text
preferences
excludedTypes
onboardingCompleted
profileDesign
updatedAt
```

Rules verify ownership, immutable UID/email/schema/createdAt, preference shape, profile-design shape, one-way onboarding completion, and server `updatedAt`.

### Profile design and palette

```text
templateId:         one of five templates
accentId:           one of five palettes
featuredArtworkIds: list, maximum six, string elements
```

A validation gap was found and corrected: the candidate previously accepted non-string `featuredArtworkIds` values. The candidate now validates element types for all six possible positions, including an empty-list path.

No rule requires featured artwork IDs to exist in `artworks`; this is a product-validation limitation, not a data access/security issue. The Flutter profile UI resolves missing IDs safely.

---

## 4. Interaction Fields and Transitions

Client path:

```text
users/{uid}/interactions/{artworkId}
```

Fields:

```text
artworkId
reaction (like/dislike/null)
saved (bool)
createdAt (server timestamp)
updatedAt (server timestamp)
```

Rules verify:

- Owner only
- Document ID equals `artworkId`
- Artwork exists
- Valid reaction
- Boolean saved
- Server timestamps
- Immutable `artworkId`/`createdAt`
- No deletion

Transitions:

- Create from like/save
- Like → dislike
- Dislike → like
- Save/unsave update
- No document deletion
- Cross-user reads/writes denied
- Anonymous writes denied

These behaviors are covered by the expanded Emulator tests.

---

## 5. Issues Found

### Issue 1 — Deployed rules are outdated

Production deployed rules are shorter and lack:

- Current profile-design validation
- Owner-scoped `users/{uid}/interactions` rules

Result: production profile-design and interaction writes may be denied.

**Status: BLOCKED pending approved deployment.**

### Issue 2 — Non-string featured IDs were accepted

The candidate’s `validProfileDesign` only checked that `featuredArtworkIds` was a list of at most six elements. It did not reject non-string values.

Correction:

- Added `validFeaturedArtworkIds`
- Validates each possible element is a string
- Added failing-then-passing tests
- Regenerated the deployment diff

**Status: CORRECTED IN CANDIDATE; NOT DEPLOYED.**

### Issue 3 — Featured IDs are not checked for existence/uniqueness

Rules do not verify that every featured artwork ID exists or is unique.

Assessment: **minor product-validation gap, not an access-control or privacy issue.** The profile parser resolves missing IDs safely; the client de-duplicates its selection.

### Issue 4 — Legacy top-level interaction rules remain

The candidate retains legacy top-level `interactions` rules for historical compatibility. Current Flutter code uses the owner-scoped subcollection, not the top-level path.

Assessment: owner-scoped; no public access; retained for compatibility. Not a deployment blocker.

---

## 6. Security Assessment

Candidate rules:

- Catalog: signed-in reads only; client writes denied
- User profiles: owner read; owner create/update; delete denied
- Interactions: owner read/create/update; delete denied
- Sponsored content: signed-in **active** reads only; client writes denied
- Anonymous access denied for protected paths
- Cross-user access denied
- Invalid fields, unknown preference values, invalid templates/palettes, non-string featured IDs, client timestamps, immutable-field changes, and deletion denied

No unintended public catalog access or ownership weakening was found.

Backend Admin SDK access is intentionally privileged and bypasses client rules; that remains a separate production verification item.

---

## 7. Compatibility Assessment

The candidate is compatible with the current implementation:

- Profile create fields match allowed create fields.
- Preference/design/onboarding updates match allowed update fields.
- Interaction creation and update fields match.
- Server timestamp use matches.
- Artwork existence checks are satisfied by the now-populated production catalog.
- Catalog reads are signed-in, matching the authenticated app flow.
- Current Flutter queries require no composite index.

**Candidate status: safe to deploy**, subject to explicit approval. No production rules or indexes were deployed.

---

## 8. Tests

```text
Firestore rules tests:  51 passed
Flutter tests:         168 passed
Backend tests:          72 passed
Data tests:            148 passed
Flutter analyze:        No issues
```

Rules test additions:

- Non-string featured artwork IDs are rejected
- Empty featured list is allowed
- Signed-in catalog reads succeed; anonymous reads fail
- Catalog writes are denied
- Active sponsored reads succeed for signed-in users
- Inactive/anonymous sponsored reads fail
- Sponsored writes denied

All 46 previously existing rules tests remain present and passing; the suite now has 51 tests because five security cases were added.

---

## 9. Deployment

**Not deployed.**

Exact command if approved:

```powershell
firebase deploy --only firestore:rules --project arttaste-5f8bc
```

No index deployment is required for current queries.

Deployment diff:

[PRODUCTION_RULES_DEPLOYMENT_DIFF.md](PRODUCTION_RULES_DEPLOYMENT_DIFF.md)

---

## 10. Remaining Approval

Await explicit approval of the exact candidate ruleset and diff before running the deployment command.

No production rules, indexes, users, profiles, interactions, sponsored content, Render resources, R2 resources, billing, or application features were changed in Phase 11.
