# ArtTaste â€” Production Readiness Master Report

**Date:** 5 December 2026  
**Production Firebase:** `arttaste-5f8bc`  
**Firestore database:** `(default)`, FIRESTORE_NATIVE, `eur3`  
**Render:** `https://arttaste-recommendation-trial.onrender.com`  
**Android package:** `com.arttaste.arttaste`

**Overall verdict: PARTIAL.** The production catalog is expanded and verified, Firestore rules match the reviewed candidate, source changes and test suites are complete, and a production APK builds. The APK now installs and the existing session, themes, CMA/Met images, feed, and authenticated backend have been verified. AIC on-device rendering and preference-specific feed combinations remain partial.

---

## Phase 15 Final Update

- Production catalog expanded from 120/29 to **144 artworks / 49 artists**.
- 24 new artworks and 20 new artists imported create-only; no existing records overwritten.
- AIC IIIF header compatibility implemented; all 7 AIC staged images return 200 with both headers.
- Profile theme backgrounds strengthened and contrast-tested.
- Onboarding hides zero-coverage categories and marks limited ones.
- Full test results: Flutter 178, backend 72, data 172, rules 51; analyze clean.
- Final APK rebuilt with the matching certificate and installed successfully over the existing app; no data was cleared. AIC rendering and preference-specific category checks remain partial.
- No uninstall/data clear was performed. The new APK is running on the phone.
- Detailed report: [PHASE_15_FINAL_CATALOG_AND_THEME_REPORT.md](PHASE_15_FINAL_CATALOG_AND_THEME_REPORT.md)
- Device report: [PHASE_15_DEVICE_VERIFICATION_REPORT.md](PHASE_15_DEVICE_VERIFICATION_REPORT.md)

---

## 1. Production Catalog â€” PASS

```text
Project:     arttaste-5f8bc
Database:    (default)
Collections: artists, artworks
Artists:      49
Artworks:    144
Paintings:    62
```

Import verification:

```text
New artists:                 20
New artworks:                24
Missing/extra IDs:            0
Missing artist references:    0
Missing timestamps:           0
Metadata mismatches:          0
Allowed collections written:  artists, artworks
```

Production collections observed: `artists`, `artworks`, `users`. No user, profile, interaction, sponsored-content, rules, or index write was made.

New catalog additions:

- Phase 14: 8 Cleveland CC0 works / 7 artists
- Phase 14C: 7 AIC public-domain works / 4 artists
- Phase 15: 9 Met Open Access paintings / 9 artists

Import tooling: `data/scripts/import_phase15_catalog.py` â€” fixed project/database, collection allowlist, ID conflict rejection, create-only bounded batches, explicit `--apply --confirm-production`, post-import verification.

---

## 2. Firestore Rules â€” PASS

- Repository candidate and deployed production rules match after BOM/line-ending normalization.
- Active ruleset: `projects/arttaste-5f8bc/rulesets/4ab152b7-3667-4356-9ed7-ae154cddc25f`.
- Rules suite: **51 passed**.
- Owner-only profiles/interactions, profile design validation, server timestamps, artwork existence checks, signed-in catalog reads, read-only client catalog writes, and active-only sponsored reads remain enforced.
- Profile/interaction writes are permitted by rules but not exercised in this task.

---

## 3. Indexes â€” PASS for current queries

Production indexes remain empty; no current query requires a composite index. No index changes were made.

---

## 4. Catalog Coverage â€” PARTIAL

Full matrix: [PHASE_15_COVERAGE_MATRIX.json](PHASE_15_COVERAGE_MATRIX.json).

- Cubism now has **7 works / 5 paintings**.
- Abstract theme has **6 works / 2 paintings**.
- Mythology has **10 works / 5 paintings**.
- Everyday Life has **9 works / 5 paintings**.
- Abstract Art remains **1 work / 1 painting**.
- Surrealism, Contemporary Art, Digital Art remain **0**.
- Impressionism, Post-Impressionism, Baroque, Renaissance, Nature, Portrait, Architecture, and Landscape meet total targets.
- Expressionism meets total 5 but has 0 paintings.
- Contemporary period remains 0.

Onboarding availability:

- Keep Cubism.
- Keep Abstract Art, Expressionism, Abstract theme, Mythology, Everyday Life as limited.
- Hide Surrealism, Contemporary Art, Digital Art, and Contemporary period from new selections.
- Canonical IDs remain for historical profiles; no remapping.

---

## 5. Recommendation Simulation

Using existing scoring, no weight changes:

| Profile | Matching | Returned |
|---|---:|---:|
| Abstract Art + Painting | 1 | 20 |
| Abstract theme + Painting | 2 | 20 |
| Cubism + Painting | 4 | 20 |
| Surrealism + Painting | 0 | 20 |
| Contemporary Art + Painting | 0 | 20 |
| Impressionism + Painting | 4 | 20 |
| Post-Impressionism + Painting | 5 | 20 |
| Mythology + Painting | 5 | 20 |
| Everyday Life + Painting | 5 | 20 |
| Digital Art | 0 | 20 |

Cubism + Painting is 4, not 5, because `DEFAULT_MAX_PER_ARTIST = 2` excludes the third Marsden Hartley Cubist painting. This is the artist-diversity cap, not the 20-item response limit or a missing record. No scoring change was made.

---

## 6. AIC Image Compatibility â€” PASS

`ArtworkImage` now sends:

- Existing `User-Agent` for all requests.
- `AIC-User-Agent` only for `www.artic.edu/iiif/2/...`.

AIC images verified:

```text
7/7 staged AIC images: HTTP 200 image/jpeg with both headers
```

Met, Wikimedia, Cleveland, R2, and unrelated hosts receive the existing `User-Agent` only. Caching, placeholder, and fallback behavior are preserved. New APK contains this change; physical rendering is blocked by the install conflict.

---

## 7. Profile Themes â€” PASS at code/test level

- Background tint increased from ~9% to 32% with template-specific bases.
- Accent colors strengthened.
- All palette pairs have visible color distance.
- Ink contrast on every background is at least 7:1 in tests.
- Filled warm surfaces corrected to meet text contrast.
- Theme picker cards use the same background mapping as the saved profile.
- Theme swatches: [PHASE_15_THEME_SWATCHES.png](PHASE_15_THEME_SWATCHES.png)
- Comparison table: [PHASE_15_THEME_COMPARISON.md](PHASE_15_THEME_COMPARISON.md)

Physical appearance/persistence after the new build could not be verified.

---

## 8. Tests

| Suite | Result |
|---|---:|
| Flutter | 178 passed |
| Backend | 72 passed |
| Data | 172 passed |
| Firestore rules | 51 passed |
| Flutter analyze | No issues |

No tests were skipped or weakened.

---

## 9. APK

```text
Path: app/build/app/outputs/flutter-apk/app-debug.apk
Size: 172,676,459 bytes
SHA-256: 2F1F17BA0835F49E038E67410D0233B9D709AA5A8D1B352460E14A44367372EC
Build time: 2026-12-05 20:20:54
Package: com.arttaste.arttaste
Config: APP_ENV=production, USE_FIREBASE_EMULATOR=false,
        API_BASE_URL=https://arttaste-recommendation-trial.onrender.com,
        RECOMMENDATION_TIMEOUT_SECONDS=90
```

The APK was installed successfully with `adb install -r`; the existing app/data was preserved.

---

## 10. Physical Device â€” BLOCKED

```text
INSTALL_FAILED_UPDATE_INCOMPATIBLE:
Existing package com.arttaste.arttaste signatures do not match newer version
```

```text
Installed certificate: 5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B
New APK certificate:   F3222DBF899BCB6DA246F3C7B72B86DA3424B50A9F0176249292AB67B251CE26
```

No uninstall, data clear, or device reset occurred. Existing app/data remains intact, but the new build is not on the phone. New theme, AIC rendering, imported works, session restore, and authenticated recommendation checks are therefore unverified.

Resolution options:

1. Provide the matching debug/release keystore.
2. Authorize uninstall/data reset (not done).
3. Verify on a separate device/emulator.

---

## 11. Remaining Blockers

1. APK signing-key mismatch blocks replacement installation.
2. Physical device verification of the final build is incomplete.
3. Abstract Art remains at one work; Surrealism/Contemporary Art/Digital Art/Contemporary period remain empty and hidden.
4. Expressionism has 5 works but 0 paintings.
5. Cubism + Painting returns 4 due the per-artist cap.
6. Render authenticated behavior and profile/interaction writes were not tested in this phase.

---

## 12. Final Verdict

**Catalog:** PASS â€” 49 artists / 144 artworks imported and verified.  
**Rules:** PASS â€” deployed rules match the reviewed candidate.  
**Application:** **PARTIAL** â€” source changes, tests, and APK build are complete; physical installation and final course-demo verification are **BLOCKED** by the signing-key conflict.

