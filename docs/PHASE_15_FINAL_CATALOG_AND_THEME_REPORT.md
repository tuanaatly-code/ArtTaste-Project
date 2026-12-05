# Phase 15 — Final Catalog, Theme, and Production Readiness Report

**Date:** 5 December 2026  
**Overall status:** **PARTIAL** — source, catalog import, tests, and APK build completed; **physical installation is BLOCKED by a signing-key conflict**.

---

## 1. Completed Source Changes

- AIC IIIF header compatibility in `ArtworkImage`:
  - Existing `User-Agent` preserved.
  - `AIC-User-Agent` added only for `www.artic.edu/iiif/2/...`.
  - Met/Wikimedia/R2/Cleveland requests unchanged.
  - `CachedNetworkImage`, cache behavior, placeholder, and fallback preserved.
- Profile theme palette strengthened:
  - More saturated accent colors.
  - Distinct tinted page backgrounds for every template/accent combination.
  - Picker template cards now show the actual selected background tint.
  - Contrast helpers corrected for warm filled surfaces.
- Centralized onboarding/profile availability:
  - Hidden zero-coverage options.
  - Limited categories indicated in onboarding and preference editing.
  - Canonical IDs remain for historical profiles; no remapping.
- Create-only production importer added with fixed project/database, allowlisted collections, ID conflict rejection, bounded create batches, and post-import verification.

No backend recommendation scoring was changed.

---

## 2. New Verified Artworks

| Source | Artworks | Artists |
|---|---:|---:|
| Phase 14 — Cleveland CC0 | 8 | 7 |
| Phase 14C — AIC public domain | 7 | 4 |
| Phase 15 — Met Open Access | 9 | 9 |
| **Total additions** | **24** | **20** |

Grand total:

```text
Artworks: 144
Artists:   49
Paintings: 62
```

The 9 Met additions are 5 Mythology paintings and 4 Everyday Life paintings, all public-domain CC0 records.

---

## 3. Production Import

Create-only import completed and verified:

```text
Before: 120 artworks / 29 artists
Planned: 24 artworks / 20 artists
After:  144 artworks / 49 artists
```

Verification:

- All 24 new artwork IDs readable.
- All 49 artist IDs readable.
- All artist references resolve.
- All imported works have `createdAt` and `updatedAt`.
- Metadata matches staged source records.
- No extra or missing IDs.
- Collections present after import: `artists`, `artworks`, `users`.
- No users, profiles, interactions, sponsored content, rules, or indexes were written.

---

## 4. Final Coverage

Full matrix: [PHASE_15_COVERAGE_MATRIX.json](PHASE_15_COVERAGE_MATRIX.json).

### Movements — total / paintings

| Category | Total | Paintings | Target | Status |
|---|---:|---:|---:|---|
| Impressionism | 16 | 7 | 5 | PASS |
| Post-Impressionism | 20 | 11 | 5 | PASS |
| Cubism | 7 | **5** | 5 | PASS |
| Expressionism | 5 | **0** | 5 | PASS total, painting-limited |
| Abstract Art | 1 | 1 | 5 | **FAIL** |
| Baroque | 20 | 12 | 5 | PASS |
| Renaissance | 15 | 9 | 5 | PASS |
| Surrealism | 0 | 0 | 5 | **FAIL** |
| Contemporary Art | 0 | 0 | 5 | **FAIL** |

### Themes — total / paintings

| Category | Total | Paintings | Target | Status |
|---|---:|---:|---:|---|
| Nature | 31 | 6 | 5 | PASS |
| Portrait | 56 | 31 | 5 | PASS |
| Architecture | 20 | 5 | 5 | PASS |
| Landscape | 25 | 7 | 5 | PASS |
| Abstract | 6 | 2 | 5 | PASS total, painting-limited |
| Mythology | 10 | **5** | 5 | PASS |
| Everyday Life | 9 | **5** | 5 | PASS |

### Artwork types

Painting **62**, Photography 20, Sculpture 20, Drawing 21, Printmaking 21, Digital Art **0**.

### Periods

Renaissance 16, Baroque 25, 19th Century 76, Modern 19, **Contemporary 0**.

---

## 5. Recommendation Simulation

Existing scoring, no weight changes.

| Profile | Matching | Returned | Fallback |
|---|---:|---:|---|
| Abstract Art + Painting | **1** | 20 | no |
| Abstract theme + Painting | **2** | 20 | no |
| Cubism + Painting | **4** | 20 | no |
| Surrealism + Painting | **0** | 20 | no |
| Contemporary Art + Painting | **0** | 20 | no |
| Impressionism + Painting | 4 | 20 | no |
| Post-Impressionism + Painting | 5 | 20 | no |
| Mythology + Painting | **5** | 20 | no |
| Everyday Life + Painting | **5** | 20 | no |
| Digital Art | **0** | 20 | yes |

### Cubism + Painting: why 4, not 5

There are five Cubist paintings, but the scorer applies `DEFAULT_MAX_PER_ARTIST = 2`. Marsden Hartley has three Cubist paintings in the catalog; only two can appear. The fifth painting is excluded by the artist-diversity cap, not by the 20-item response limit and not by missing data.

This was documented rather than changing scoring. A future product decision could raise the per-artist cap for tightly targeted movement+painting queries, but that requires a separately reviewed change and regression tests.

---

## 6. AIC Image Verification

AIC requires both:

```text
User-Agent: ArtTaste/1.0 (art discovery app)
AIC-User-Agent: ArtTaste/1.0 (art discovery app)
```

All 7 AIC staged images returned HTTP 200 `image/jpeg` with both headers.

The new APK contains the host-scoped header selection. The physical app could not be tested because installation was blocked by signing.

---

## 7. Profile Theme Improvements

- Background tint changed from a barely visible 9% blend to a **32% blend** against template-specific paper bases.
- Accent colors are more saturated.
- Dark and neutral backgrounds were separated to avoid near-identical shades.
- Warm filled surfaces are darkened where needed to maintain text contrast.
- Template picker cards now use the actual selected background palette.
- Tests enforce:
  - Unique palettes per accent.
  - Visible color distance between pairs.
  - Ink contrast ≥ 7:1 on all palette backgrounds.
  - Existing contrast requirements on accent surfaces.

Theme swatches: [PHASE_15_THEME_SWATCHES.png](PHASE_15_THEME_SWATCHES.png)  
Comparison table: [PHASE_15_THEME_COMPARISON.md](PHASE_15_THEME_COMPARISON.md)

Physical visual verification is blocked by the signing conflict.

---

## 8. Onboarding Availability

Final decision:

| Category | Decision |
|---|---|
| Cubism | Keep — 7 total / 5 paintings |
| Abstract Art | Keep as limited — 1 painting |
| Expressionism | Keep as limited — 5 works, 0 paintings |
| Abstract theme | Keep as limited — 6 total / 2 paintings |
| Mythology | Keep as limited for painting depth — 5 paintings now |
| Everyday Life | Keep as limited for painting depth — 5 paintings now |
| Surrealism | Hide — 0 works |
| Contemporary Art | Hide — 0 works |
| Contemporary period | Hide — 0 works |
| Digital Art | Hide — 0 works |

Canonical IDs remain in the backend and historical profile documents are untouched. The onboarding and preference editor share `ArtTasteAvailability`.

---

## 9. Test Results

| Suite | Result |
|---|---:|
| Flutter tests | **178 passed** |
| Backend tests | **72 passed** |
| Data tests | **172 passed** |
| Firestore rules tests | **51 passed** |
| Flutter analyze | **No issues** |

New tests cover AIC header scoping, header preservation, non-AIC hosts, fallback/source contract, theme uniqueness/contrast, availability filtering, Met staging, and final catalog coverage.

---

## 10. Production APK

| Field | Value |
|---|---|
| Path | `app/build/app/outputs/flutter-apk/app-debug.apk` |
| Size | 172,676,459 bytes |
| SHA-256 | `A210BDBA1CEDA7C0D8B58C99410E8503789BF5A636E49F7170CC1E42912415F2` |
| Package | `com.arttaste.arttaste` |
| Build time | 5 December 2026 20:15:30 |
| Build type | debug APK, production-configured |

Build command:

```powershell
flutter build apk --debug \
  --dart-define=APP_ENV=production \
  --dart-define=USE_FIREBASE_EMULATOR=false \
  --dart-define=API_BASE_URL=https://arttaste-recommendation-trial.onrender.com \
  --dart-define=RECOMMENDATION_TIMEOUT_SECONDS=90
```

---

## 11. Physical Device Status

**BLOCKED.**

Installation failed:

```text
INSTALL_FAILED_UPDATE_INCOMPATIBLE:
Existing package com.arttaste.arttaste signatures do not match newer version
```

Certificate fingerprints:

```text
Installed APK: 5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B
New APK:       F3222DBF899BCB6DA246F3C7B72B86DA3424B50A9F0176249292AB67B251CE26
```

No uninstall, data clear, or device reset was performed. The existing app/data remains intact, but the new source/theme/AIC/catalog build is **not running on the phone**.

Physical checks not completed:

- New theme picker/profile visuals
- Theme persistence under the new build
- AIC image rendering in the new app
- Newly imported works in the new feed
- Authenticated recommendation request from the new APK

---

## 12. Remaining Blockers

1. **Signing-key conflict** blocks replacement install. Options:
   - Supply the original debug/release keystore to sign the new APK with the installed certificate.
   - Authorize a one-time uninstall/data reset (not done; would remove local session/data).
   - Install on a separate device/emulator for course demo.
2. **Abstract Art** remains 1 work.
3. **Surrealism, Contemporary Art, Digital Art, Contemporary period** remain 0 and are hidden from new selections.
4. **Expressionism** has 5 works but 0 paintings.
5. **Mythology/Everyday Life/Abstract theme** are painting-limited despite passing total targets.
6. **Cubism + Painting** returns 4 due the per-artist diversity cap; scoring was not changed.
7. Physical-device verification of the final APK is pending.

---

## Final Verdict

**PARTIAL.**

The catalog is imported and verified, source changes and tests are complete, and the production APK builds correctly. The final course-demo device verification is **BLOCKED by the APK signing-key mismatch** and must not be called production-ready until the new APK is installed and the physical checks pass.
