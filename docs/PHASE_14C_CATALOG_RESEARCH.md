# Phase 14C — AIC Catalog Research

**Date:** 5 December 2026  
**Status:** Staging proposal only — production unchanged  
**Verdict:** **PARTIAL**

---

## 1. Result

Seven AIC public-domain artworks were verified and staged separately in Phase 14C.

| Addition | Count |
|---|---:|
| New AIC artworks | 7 |
| New artists | 4 |
| New paintings | 4 |
| New sculptures | 3 |
| Combined artworks (120 + 8 + 7) | **135** |
| Combined artists | **40** |
| Combined paintings | **53** |

All seven AIC images returned HTTP 200 `image/jpeg` when both the app’s `User-Agent` and `AIC-User-Agent` were supplied.

They are **not importable under the current app behavior** because `ArtworkImage` does not send the AIC header. The compatibility plan is [PHASE_14C_AIC_COMPATIBILITY_PLAN.md](PHASE_14C_AIC_COMPATIBILITY_PLAN.md).

---

## 2. Verified AIC Additions

### Cubism — three paintings

| ID | Title | Artist | Type | Date | Credit | Source |
|---|---|---|---|---|---|---|
| `aic_65916` | Movement | Marsden Hartley | painting | 1913 | Alfred Stieglitz Collection | https://www.artic.edu/artworks/65916 |
| `aic_65920` | Provincetown | Marsden Hartley | painting | 1916 | Alfred Stieglitz Collection | https://www.artic.edu/artworks/65920 |
| `aic_65940` | Still Life No. 3 | Marsden Hartley | painting | 1923 | Alfred Stieglitz Collection | https://www.artic.edu/artworks/65940 |

AIC metadata for all three includes the exact style title **Cubism** (`style_titles` also includes Modernism). They are public-domain records.

### Abstract theme — one painting, three sculptures

| ID | Title | Artist | Type | Date | Credit | Source |
|---|---|---|---|---|---|---|
| `aic_27943` | Mahana no atua (Day of the God) | Paul Gauguin | painting | 1894 | Helen Birch Bartlett Memorial Collection | https://www.artic.edu/artworks/27943 |
| `aic_155958` | Tapper (Iroke Ifa) | Yoruba (Owo region) | sculpture | 17th/18th century | Gift of Richard Faletti, the Faletti Family Collection | https://www.artic.edu/artworks/155958 |
| `aic_187528` | Head | Fang | sculpture | mid–late 19th century | Frederick W. Renshaw Acquisition Fund; Robert Allerton and Ada Turnbull Hertle endowments; Robert Allerton Income Fund; Gladys N. Anderson Endowment | https://www.artic.edu/artworks/187528 |
| `aic_198318` | Double-Faced Female Figurine | Tlatilco | sculpture | 500–400 BCE | Gift of Ethel and Julian Goldsmith | https://www.artic.edu/artworks/198318 |

Each AIC record has explicit **abstract**/abstract-figure tags:

- `aic_27943`: subject tag `abstract`
- `aic_155958`: `abstract patterns`
- `aic_187528`: `abstract figures`
- `aic_198318`: `abstract figures`

Gauguin’s movement remains `post_impressionism`; the abstract tag is a theme, not a movement. The three sculptures have no app movement assignment.

### Images

```text
https://www.artic.edu/iiif/2/{image_id}/full/843,/0/default.jpg
```

All seven verified:

```text
Both User-Agent + AIC-User-Agent → 200 image/jpeg
```

Hosting/rights: AIC public-domain images; staging uses `license: "Public Domain"` and the AIC image-licensing URL. No proxy or rehosting.

### New artists

| Artist ID | Name | Source ID | Type |
|---|---|---|---|
| `artist_marsden_hartley` | Marsden Hartley | 34853 | individual |
| `artist_yoruba_owo` | Yoruba (Owo region) | 38474 | collective |
| `artist_fang` | Fang | 44224 | collective |
| `artist_tlatilco` | Tlatilco | 37711 | collective |

Paul Gauguin already exists as `artist_paul_gauguin`; the existing record is reused.

---

## 3. Updated Coverage

Full machine-readable matrix: [PHASE_14C_COVERAGE_MATRIX.json](PHASE_14C_COVERAGE_MATRIX.json).

### Movements — total / paintings

| Category | Production | Phase 14 | Phase 14C | Paintings | Target | Status |
|---|---:|---:|---:|---:|---:|---|
| Impressionism | 16 | 16 | 16 | 7 | 5 | PASS |
| Post-Impressionism | 19 | 19 | 20 | 11 | 5 | PASS |
| Surrealism | 0 | 0 | 0 | 0 | 5 | **FAIL** |
| Cubism | 0 | 4 | **7** | **5** | 5 | **PASS** |
| Expressionism | 5 | 5 | 5 | 0 | 5 | PASS |
| Abstract Art | 0 | 1 | 1 | 1 | 5 | **FAIL** |
| Baroque | 20 | 20 | 20 | 12 | 5 | PASS |
| Renaissance | 15 | 15 | 15 | 9 | 5 | PASS |
| Contemporary Art | 0 | 0 | 0 | 0 | 5 | **FAIL** |

### Themes — total / paintings

| Category | Production | Phase 14 | Phase 14C | Paintings | Target | Status |
|---|---:|---:|---:|---:|---:|---|
| Nature | 31 | 31 | 31 | 6 | 5 | PASS |
| Portrait | 56 | 56 | 56 | 31 | 5 | PASS |
| Architecture | 20 | 20 | 20 | 5 | 5 | PASS |
| Landscape | 25 | 25 | 25 | 7 | 5 | PASS |
| Abstract | 1 | 2 | **6** | 2 | 5 | **PASS** |
| Mythology | 4 | 5 | 5 | 0 | 5 | PASS |
| Everyday Life | 3 | 5 | 5 | 1 | 5 | PASS |

### Artwork types

| Category | Production | Phase 14C | Target | Status |
|---|---:|---:|---:|---|
| Painting | 45 | 53 | 5 | PASS |
| Photography | 20 | 20 | 5 | PASS |
| Sculpture | 15 | 20 | 5 | PASS |
| Digital Art | 0 | 0 | 5 | **FAIL** |
| Drawing | 20 | 21 | 5 | PASS |
| Printmaking | 20 | 21 | 5 | PASS |

### Periods

- Renaissance 15, Baroque 24, 19th Century 75, Modern 19, Contemporary **0**.
- No period target was specified; Contemporary remains an empty selectable period.

### Remaining gaps

- **Abstract Art:** 1 total / 1 painting. AIC’s only public-domain record with exact `Abstract` style is a quilt/textile, not an app-supported artwork type. No abstract painting was added.
- **Surrealism:** 0. AIC public-domain exact-style count was 0.
- **Contemporary Art:** 0. AIC public-domain exact-style count was 0.
- **Digital Art:** 0. No eligible public-domain digital works were found.
- **Contemporary period:** 0.
- **Painting-specific abstract theme:** 2 paintings (met_340612 is a drawing; Mondrian and Gauguin are the two paintings).
- **Mythology:** 5 total but **0 paintings**.
- **Everyday Life:** 5 total but **1 painting**.
- **Expressionism:** 5 total but **0 paintings**.

Cubism and the Abstract theme now meet the 5-work total target; this does not mean full catalog coverage.

---

## 4. Recommendation Simulation

Existing scoring, no weight changes, combined 135-work catalog.

| Profile | Matching | Returned | Fallback |
|---|---:|---:|---|
| Abstract Art + Painting | **1** | 20 | no |
| Cubism + Painting | **4** | 20 | no |
| Surrealism + Painting | **0** | 20 | no |
| Contemporary Art + Painting | **0** | 20 | no |
| Abstract theme + Painting | **2** | 20 | no |
| Digital Art | **0** | 20 | yes |
| Impressionism only | 16 | 20 | yes |
| Post-Impressionism only | 20 | 20 | no |
| Cubism only | 7 | 20 | yes |
| Expressionism only | 5 | 20 | yes |
| Abstract Art only | 1 | 20 | yes |
| Baroque only | 20 | 20 | no |
| Renaissance only | 15 | 20 | yes |
| Nature theme | 20 | 20 | no |
| Portrait theme | 20 | 20 | no |
| Architecture theme | 20 | 20 | no |
| Landscape theme | 20 | 20 | no |
| Abstract theme | 6 | 20 | yes |
| Mythology theme | 5 | 20 | yes |
| Everyday Life theme | 5 | 20 | yes |
| Painting type | 20 | 20 | no |
| Photography type | 20 | 20 | no |
| Sculpture type | 20 | 20 | no |
| Drawing type | 20 | 20 | no |
| Printmaking type | 20 | 20 | no |

`Cubism + Painting` returns 4 matching items even though five Cubist paintings exist; the fifth is not in the top-20 returned under the current type-priority scoring. This is a ranking/limit effect, not an additional catalog gap.

---

## 5. Digital Art Decision

A. **Remove from selectable onboarding, preserve backend identifier**

- Prevents selecting an unsupported category.
- Requires an onboarding/UI change.
- Backend identifier remains available for future content.

B. **Keep visible with explicit unavailable state**

- Communicates future intent.
- Requires copy/disabled-state work.
- Still adds a dead-end preference unless disabled.

**Recommendation:** choose **A** for the current release, because no verified digital works exist and selection currently produces zero matches plus fallback content. If removal causes profile migration/UI complications, use **B** with the option disabled, not selectable.

No UI change was implemented.

---

## 6. Validation

```text
Full data suite: 169 passed
```

Phase 14C checks:

- 7 unique AIC IDs; no collision with production or Phase 14/14B
- 4 new artist records; existing Gauguin reused
- Artist references
- Canonical movement/type/theme/period values
- `isPublicDomain: true` and `license: Public Domain`
- AIC IIIF image URLs on `www.artic.edu`
- Source/credit metadata
- 135 combined artworks / 40 artists / 53 paintings
- Cubism 7 total / 5 paintings
- Abstract theme 6 total / 2 paintings
- Cubism/Abstract target statuses

AIC images separately checked: **7/7 HTTP 200 image/jpeg** with both headers.

---

## 7. Final Verdict

**PARTIAL — 7 AIC works staged; Cubism and Abstract-theme totals reach 5, but Abstract Art, Surrealism, Contemporary Art, Digital Art, and the Contemporary period remain unsupported, and several themes lack painting-specific depth.**

No production Firestore, Auth, profile, interaction, rules, indexes, Render, R2, billing, deployment, or application source changes were made.
