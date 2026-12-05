# Phase 12 — Post-Deployment Rules Verification

**Date:** 5 December 2026  
**Project:** `arttaste-5f8bc`  
**Status:** **VERIFIED — deployed rules match the reviewed candidate**

---

## 1. Deployment Under Verification

The user deployed the rules with:

```powershell
firebase.cmd deploy --only firestore:rules --project arttaste-5f8bc
```

The deployment reported compilation and release success. This phase independently verified the live release through the Firebase Rules API.

---

## 2. Exact Deployed-vs-Repository Comparison

- Repository candidate: `firebase/firestore.rules`
- Live release: `projects/arttaste-5f8bc/releases/cloud.firestore`
- Active ruleset: `projects/arttaste-5f8bc/rulesets/4ab152b7-3667-4356-9ed7-ae154cddc25f`
- Release update time: `2026-12-05T16:00:58.812021Z`

### Result

```text
Deployed normalized length: 9,581 characters
Candidate normalized length: 9,581 characters
Normalized content match:    TRUE
Semantic diff lines:         0
```

Raw SHA-256 values differ because the deployed source and local file have BOM/line-ending transport differences:

```text
Deployed raw SHA-256:  692083242db039628d242868d802d4cdd92f3b93986bdb7b5058dd9ed17099ee
Candidate raw SHA-256: 006629f8a46bd766c89e759a64742c79fa20773cd9a00847cec9bafb9f8ac8de
```

After normalizing only BOM/CRLF line endings, the rules are identical. There is no semantic difference.

---

## 3. Security Property Verification

| Property | Result |
|---|---|
| Owner-only profile reads | **PASS** |
| Owner-only profile updates | **PASS** |
| Owner-scoped `users/{uid}/interactions/{artworkId}` rules | **PASS** |
| Profile design/template/accent validation | **PASS** |
| String validation for every `featuredArtworkIds` element | **PASS** — 6 element checks present |
| Server timestamp validation | **PASS** |
| Artwork existence checks for interactions | **PASS** |
| Signed-in-only catalog reads | **PASS** |
| Client catalog writes denied | **PASS** |
| Active-only sponsored-content reads | **PASS** |
| Profile deletion denied | **PASS** |
| Interaction subcollection deletion denied | **PASS** |
| Legacy top-level interaction deletion | Owner-only; retained for historical compatibility |

No unintended public access was found.

---

## 4. Deletion Rules Note

The current client does not use the legacy top-level `interactions` collection. It uses:

```text
users/{uid}/interactions/{artworkId}
```

The owner-scoped interaction subcollection explicitly denies deletion. The legacy top-level interaction path still permits owner-only deletion for compatibility; it is not public and is not used by the current client.

---

## 5. Indexes

Production indexes remain unchanged:

```json
{
  "indexes": [],
  "fieldOverrides": []
}
```

Current queries still require no composite index. No indexes were deployed or modified.

---

## 6. Rules Tests

```text
Firestore rules tests: 51 passed
```

The full existing suite passed, including the five Phase 11 security additions:

- Non-string featured artwork IDs rejected
- Empty featured list allowed
- Signed-in catalog reads / anonymous denial
- Catalog writes denied
- Sponsored active-only reads and write denial

All previous 46 tests remain present.

---

## 7. No Production Writes in This Phase

Phase 12 performed only read-only verification and local tests:

- No production Auth users created
- No production profile or interaction writes
- No production Firestore documents written
- No indexes deployed
- No Firebase settings or Authentication configuration changed
- No Render, R2, billing, or application feature changes
- No credentials or tokens exposed

The rules deployment itself was performed by the user before this verification.

---

## 8. Remaining Blockers Before Physical Testing

1. No approved production test account.
2. No authenticated Render recommendation test.
3. Render service-account Firestore access is still independently unverified.
4. Physical-device test with local services stopped has not been performed.
5. Render cold-start behavior has not been tested.
6. Current catalog image URLs use Met/Commons; R2-specific delivery is not exercised by the current data.

Rules deployment is no longer a blocker.

---

## 9. Verdict

**Firestore rules: PASS — deployed rules match the reviewed repository candidate after transport normalization.**

**Overall production readiness: NOT PRODUCTION-READY** because the production test account, authenticated backend, profile/interaction writes, and physical-device tests remain unverified.

No production data was written in Phase 12.
