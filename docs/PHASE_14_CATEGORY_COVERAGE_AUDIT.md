# Phase 14 — Category Coverage Audit

**Date:** 5 December 2026  
**Scope:** Read-only production audit plus separate staging proposal  
**Final verdict:** **PARTIAL**

Full machine-readable before/after IDs: [PHASE_14_COVERAGE_MATRIX.json](PHASE_14_COVERAGE_MATRIX.json)

---

## 1. Complete Selectable Taxonomy

These are the canonical identifiers in the Flutter and backend vocabularies. Labels come from the onboarding `_label()` capitalization logic.

### Art movements — 9

| Display label | Canonical identifier |
|---|---|
| Impressionism | `impressionism` |
| Post-Impressionism | `post_impressionism` |
| Surrealism | `surrealism` |
| Cubism | `cubism` |
| Expressionism | `expressionism` |
| Abstract Art | `abstract_art` |
| Baroque | `baroque` |
| Renaissance | `renaissance` |
| Contemporary Art | `contemporary_art` |

### Artwork types — 6

Painting, Photography, Sculpture, Digital Art, Drawing, Printmaking (`painting`, `photography`, `sculpture`, `digital_art`, `drawing`, `printmaking`).

### Themes — 7

Nature, Portrait, Architecture, Landscape, Abstract, Mythology, Everyday Life (`nature`, `portrait`, `architecture`, `landscape`, `abstract`, `mythology`, `everyday_life`).

### Colors — 5

Warm, Cool, Pastel, Dark, Neutral (`warm`, `cool`, `pastel`, `dark`, `neutral`).

### Periods — 5

Renaissance, Baroque, 19th Century, Modern, Contemporary (`renaissance`, `baroque`, `19th_century`, `modern`, `contemporary`).

### Additional preference state

- `excludedTypes` is selectable in the final onboarding step and is a type exclusion list, not a positive category.
- `preferences.version` is currently `1`.
- No other selectable preference categories exist in onboarding or profile editing.

---

## 2. Before/After Coverage Matrix

Targets apply only to movements, artwork types, and themes, as specified: **minimum 5 distinct artworks**.

### Movements

| Display | Canonical | Before | After | Target | Status |
|---|---|---:|---:|---:|---|
| Impressionism | `impressionism` | 16 | 16 | 5 | PASS |
| Post-Impressionism | `post_impressionism` | 19 | 19 | 5 | PASS |
| Surrealism | `surrealism` | 0 | 0 | 5 | **FAIL** |
| Cubism | `cubism` | 0 | 4 | 5 | **FAIL** |
| Expressionism | `expressionism` | 5 | 5 | 5 | PASS |
| Abstract Art | `abstract_art` | 0 | 1 | 5 | **FAIL** |
| Baroque | `baroque` | 20 | 20 | 5 | PASS |
| Renaissance | `renaissance` | 15 | 15 | 5 | PASS |
| Contemporary Art | `contemporary_art` | 0 | 0 | 5 | **FAIL** |

### Artwork types

| Display | Canonical | Before | After | Target | Status |
|---|---|---:|---:|---:|---|
| Painting | `painting` | 45 | 49 | 5 | PASS |
| Photography | `photography` | 20 | 20 | 5 | PASS |
| Sculpture | `sculpture` | 15 | 17 | 5 | PASS |
| Digital Art | `digital_art` | 0 | 0 | 5 | **FAIL** |
| Drawing | `drawing` | 20 | 21 | 5 | PASS |
| Printmaking | `printmaking` | 20 | 21 | 5 | PASS |

### Themes

| Display | Canonical | Before | After | Target | Status |
|---|---|---:|---:|---:|---|
| Nature | `nature` | 31 | 31 | 5 | PASS |
| Portrait | `portrait` | 56 | 56 | 5 | PASS |
| Architecture | `architecture` | 20 | 20 | 5 | PASS |
| Landscape | `landscape` | 25 | 25 | 5 | PASS |
| Abstract | `abstract` | 1 | 2 | 5 | **FAIL** |
| Mythology | `mythology` | 4 | 5 | 5 | PASS |
| Everyday Life | `everyday_life` | 3 | 5 | 5 | PASS |

### Colors (no target assigned)

| Canonical | Before | After |
|---|---:|---:|
| `warm` | 71 | 72 |
| `cool` | 11 | 12 |
| `pastel` | 11 | 11 |
| `dark` | 27 | 27 |
| `neutral` | 36 | 37 |

All color categories already had at least 5 works.

### Periods (no target assigned)

| Canonical | Before | After | Note |
|---|---:|---:|---|
| `renaissance` | 15 | 15 | Covered |
| `baroque` | 23 | 24 | Covered |
| `19th_century` | 72 | 73 | Covered |
| `modern` | 10 | 16 | Covered |
| `contemporary` | 0 | 0 | **No coverage** |

The specification only requires 5 for movements, types, and themes, but Contemporary period remains a user-selectable category with zero works and must be documented as a gap.

---

## 3. Totals

| Item | Before | After |
|---|---:|---:|
| Artworks | 120 | 128 |
| Artists | 29 | 36 |
| Unique staging additions | — | 8 |
| New artists | — | 7 |

Existing artist `artist_antonio_canova` was reused for the Canova sculpture; no duplicate Canova artist record was created.

---

## 4. Categories Still Below Target

### Cubism — 4/5

After IDs:

```text
cma_164630
cma_146806
cma_715339
cma_142692
```

A fifth exact public-domain Cubism work could not be added safely. AIC has three additional public-domain Cubism works, but their IIIF images return **HTTP 403** without the required `AIC-User-Agent` header, which the app does not send. The CMA search also returned Vorticist and Cubism-adjacent works, but those are not labelled Cubism and were not force-classified.

### Abstract Art — 1/5

After ID:

```text
cma_143278
```

AIC has one public-domain record with the exact `Abstract` style, but it is a quilt/textile, not one of the app’s supported types, and its image is subject to the same AIC header restriction. No additional legally usable, properly documented abstract works were found in CMA’s CC0 set.

### Surrealism — 0/5

AIC public-domain Surrealism count: **0**. CMA has no exact public-domain Surrealism record. The CMA “Surrealism” search results are unrelated works whose metadata does not label them Surrealist. No works were fabricated or labelled by visual resemblance.

### Contemporary Art — 0/5

AIC public-domain Contemporary style: **0**. CMA’s broad “contemporary” matches are not contemporary-art metadata. Public-domain contemporary works with usable images are not available from these sources.

### Digital Art — 0/5

No public-domain Digital Art records with usable images were found in AIC or CMA. No work was relabelled from a digital print or photograph to digital art.

### Abstract theme — 2/5

After IDs:

```text
met_340612
cma_143278
```

Additional AIC public-domain works with explicit “abstract” subjects exist, but their images are blocked by the AIC image-server header requirement. No further CMA CC0 works with reliable abstract subject metadata were found.

### Contemporary period — 0

No period target was specified, but this selectable period remains empty.

---

## 5. Source and Rights Findings

### Art Institute of Chicago

- AIC API data is CC0, but the image server requires an `AIC-User-Agent` header.
- AIC image HEAD without that header: **403 Forbidden**.
- AIC image HEAD with the required header: **200 image/jpeg**.
- The Flutter app does not send an AIC-specific image header; therefore AIC image URLs are not safely app-compatible without an app change or rehosting.
- Public-domain exact-style counts:
  - Cubism: 3
  - Abstract: 1 (textile, unsupported type)
  - Surrealism: 0
  - Contemporary: 0

### Cleveland Museum of Art

- All staged records have `share_license_status: CC0`.
- All eight staged image URLs returned **HTTP 200**, `image/jpeg`.
- CMA source descriptions explicitly support the assigned Cubism, abstract, mythology, and everyday-life metadata.
- CMA provides enough images but not enough exact public-domain Surrealism, Contemporary Art, Digital Art, or Abstract Art records to reach the targets.

### Metropolitan Museum of Art

Existing catalog works are Met Open Access. The Met search endpoint returned HTTP 410 during this audit; no new Met records were staged without verified metadata and rights.

---

## 6. Recommendation Simulation

Existing backend `recommend()` used unchanged, with no scoring changes. Profiles were simulated statelessly; no production account or interactions were used.

`matching` = returned items that satisfy the selected category. A total of 20 may include fallback/non-matching works.

| Simulated profile | Matching returned | Total returned | Fallback |
|---|---:|---:|---|
| Impressionism only | 16 | 20 | yes |
| Post-Impressionism only | 19 | 20 | yes |
| Surrealism only | **0** | 20 | yes |
| Cubism only | **4** | 20 | yes |
| Expressionism only | 5 | 20 | yes |
| Abstract Art only | **1** | 20 | yes |
| Baroque only | 20 | 20 | no |
| Renaissance only | 15 | 20 | yes |
| Contemporary Art only | **0** | 20 | yes |
| Nature theme | 20 | 20 | no |
| Portrait theme | 20 | 20 | no |
| Architecture theme | 20 | 20 | no |
| Landscape theme | 20 | 20 | no |
| Abstract theme | **2** | 20 | yes |
| Mythology theme | 5 | 20 | yes |
| Everyday Life theme | 5 | 20 | yes |
| Painting type | 20 | 20 | no |
| Photography type | 20 | 20 | no |
| Sculpture type | 17 | 20 | yes |
| Digital Art type | **0** | 20 | yes |
| Drawing type | 20 | 20 | no |
| Printmaking type | 20 | 20 | no |
| Abstract Art + Painting + Abstract | **1** | 20 | no |
| Cubism + Painting | **2** | 20 | no |
| Surrealism + Painting | **0** | 20 | no |
| Impressionism + Painting | 4 | 20 | no |
| Contemporary Art + Painting | **0** | 20 | no |
| Digital Art + Contemporary | **0** | 20 | yes |

The `Cubism + Painting` result is 2 because only two of the four staged Cubism works are paintings. `Abstract Art + Painting + Abstract` is one work: `cma_143278`.

---

## 7. Validation Results

Staging dataset:

- `data/curated/staging/phase14_artworks.json`
- `data/curated/staging/phase14_artists.json`
- Validation tests: `data/tests/test_phase14_staging.py`

Results:

```text
Staging tests: 11 passed
Full data tests: 159 passed
```

Checks covered:

- Unique artwork IDs and no collisions with the 120 production IDs
- Unique artist IDs and no collisions
- Artist references
- Required fields and types
- Canonical movement/type/theme/color/period identifiers
- Public-domain and CC0 declarations
- Source and credit metadata
- HTTPS CMA image URLs
- Exact before/after coverage guards
- Regression guard ensuring target gaps are not overstated

Image validation:

```text
8/8 staged images: HTTP 200, image/jpeg
```

All records remain staging-only. No production writes were performed.

---

## 8. Why the Result Is Partial

Three independent limits prevent full coverage:

1. **Licensing:** The missing movements are mostly twentieth-century works whose images are not open access. Public-domain candidates are scarce.
2. **Image compatibility:** AIC images require an `AIC-User-Agent` header that the app does not send.
3. **Taxonomy semantics:** Vorticism, Neoclassicism, digital prints, and decorative “abstract” patterns are not the same as the app’s Cubism, Surrealism, Contemporary Art, Digital Art, or Abstract Art identifiers. Re-labelling them would be inaccurate.

The correct next step is either:

- approve a small number of licensed (not necessarily public-domain) works with explicit permission and attribution, or
- accept documented partial coverage and adjust onboarding/product expectations.

No such production import is authorized or performed here.

---

## 9. Verdict

**PARTIAL — some categories meet the 5-work target; Cubism, Abstract Art, Surrealism, Contemporary Art, Digital Art, and the Abstract theme remain below target.**

No production Firestore, Firebase, Auth, rules, indexes, Render, R2, billing, or application code was changed.
