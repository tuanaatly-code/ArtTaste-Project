# Phase 14B — Extended Open-Access Source Research

**Date:** 5 December 2026  
**Scope:** Read-only research and separate staging proposal  
**Final verdict:** **BLOCKED** — no new eligible candidates found

---

## 1. Executive Summary

Phase 14B found **no new artwork** that simultaneously satisfies:

- The ArtTaste category taxonomy
- Reliable movement/metadata attribution
- An app-compatible image URL
- A documented open licence

The Phase 14 staging batch remains 8 verified CMA CC0 works. The Phase 14B staging files are intentionally **empty** rather than populated with unverified or mislabelled records.

Current combined proposal:

```text
Production:              120 artworks
Phase 14 staged:           8 artworks
Phase 14B staged:          0 artworks
Combined proposal:       128 artworks
Artists (combined):       36
Paintings (combined):     49
```

The remaining gaps are:

- Cubism: 4/5 total, only 2 paintings
- Abstract Art: 1/5 total, 1 painting
- Surrealism: 0/5
- Contemporary Art: 0/5
- Digital Art: 0/5
- Abstract theme: 2/5 total, 1 painting
- Contemporary period: 0

---

## 2. AIC Image Investigation

### Official requirement

The AIC API documentation states:

- Images are served through a separate IIIF Image API.
- The recommended URL is `https://www.artic.edu/iiif/2/{image_id}/full/843,/0/default.jpg`.
- Requests must include an **`AIC-User-Agent`** header with the project name and contact email.
- Only public-domain images should be used for reuse.

### Behaviour observed

| Request headers | Result |
|---|---|
| No headers | HTTP 403 |
| `User-Agent: ArtTaste/1.0 (art discovery app)` | HTTP 403 |
| `AIC-User-Agent: ArtTaste/1.0 (audit)` | HTTP 403 |
| Both the app `User-Agent` and `AIC-User-Agent` | HTTP 200 `image/jpeg` |

The app’s current `ArtworkImage` sends only:

```dart
const artworkImageHeaders = <String, String>{
  'User-Agent': artworkImageUserAgent,
};
```

It uses `CachedNetworkImage(httpHeaders: artworkImageHeaders)`. `CachedNetworkImage` supports headers, but the application does not currently send `AIC-User-Agent`.

### Conclusion

- AIC metadata and rights permit public-domain use.
- AIC images **cannot be used with the current shipped image loader**.
- Sending the required header would require an app code change.
- A free third-party image proxy or rehosting would introduce external infrastructure/availability/privacy risk and was **not** used.
- No app or image-delivery configuration was modified.

If the app later adds a source-specific header or an approved image proxy, AIC’s 3 public-domain Cubism works and 1 abstract-style work could be revisited. They were not staged now.

---

## 3. Source Research

| Source | Access/Rights finding | Candidate result |
|---|---|---|
| Art Institute of Chicago | Public-domain API records; images require `AIC-User-Agent`; current app cannot send it | Blocked by image compatibility |
| The Metropolitan Museum of Art | Official Open Access CSV downloaded; 341,146,858 bytes; 1,192 records for the target modern artists; **0 public-domain records** | No eligible modern works |
| Cleveland Museum of Art | 41,905 CC0 images; Phase 14 8 works verified | No additional exact category works |
| Smithsonian Open Access | Site/API returned request-verification/403; API access requires an API key not available here | Not verified |
| Rijksmuseum | Open-data policy confirmed; API registration/key access not available here | No verified candidates |
| National Gallery of Art | Public open-access image policy, but `/artworks` API endpoint returned 404; no bulk API path established | No verified candidates |

### Met detail

Official repository: `https://github.com/metmuseum/openaccess`

The CSV was scanned with the exact artist names for Kandinsky, Mondrian, Picasso, Braque, Gris, Miró, Max Ernst, Dalí, Magritte, Klee, Léger, Hartley, Pollock, Frank Stella, Masson, Duchamp, Picabia, Tanguy, Chagall, and O’Keeffe.

```text
Target modern artist records: 1,192
Public-domain records:            0
```

Met’s modern works are not available under the Open Access public-domain image terms in the downloaded dataset.

---

## 4. Updated Coverage

Full machine-readable matrix: [PHASE_14B_COVERAGE_MATRIX.json](PHASE_14B_COVERAGE_MATRIX.json).

### Movements — total / paintings

| Category | Production | Combined | Paintings | Target | Status |
|---|---:|---:|---:|---:|---|
| Impressionism | 16 | 16 | 7 | 5 | PASS |
| Post-Impressionism | 19 | 19 | 10 | 5 | PASS |
| Surrealism | 0 | 0 | 0 | 5 | **FAIL** |
| Cubism | 0 | 4 | 2 | 5 | **FAIL** |
| Expressionism | 5 | 5 | 0 | 5 | PASS |
| Abstract Art | 0 | 1 | 1 | 5 | **FAIL** |
| Baroque | 20 | 20 | 12 | 5 | PASS |
| Renaissance | 15 | 15 | 9 | 5 | PASS |
| Contemporary Art | 0 | 0 | 0 | 5 | **FAIL** |

### Artwork types — total / paintings

| Category | Production | Combined | Paintings | Target | Status |
|---|---:|---:|---:|---:|---|
| Painting | 45 | 49 | 49 | 5 | PASS |
| Photography | 20 | 20 | 0 | 5 | PASS |
| Sculpture | 15 | 17 | 0 | 5 | PASS |
| Digital Art | 0 | 0 | 0 | 5 | **FAIL** |
| Drawing | 20 | 21 | 0 | 5 | PASS |
| Printmaking | 20 | 21 | 0 | 5 | PASS |

### Themes — total / paintings

| Category | Production | Combined | Paintings | Target | Status |
|---|---:|---:|---:|---:|---|
| Nature | 31 | 31 | 6 | 5 | PASS |
| Portrait | 56 | 56 | 31 | 5 | PASS |
| Architecture | 20 | 20 | 5 | 5 | PASS |
| Landscape | 25 | 25 | 7 | 5 | PASS |
| Abstract | 1 | 2 | 1 | 5 | **FAIL** |
| Mythology | 4 | 5 | 0 | 5 | PASS |
| Everyday Life | 3 | 5 | 1 | 5 | PASS |

### Colors and periods

- Colors remain covered: warm 72, cool 12, pastel 11, dark 27, neutral 37.
- Periods: renaissance 15, baroque 24, 19th_century 73, modern 16, contemporary **0**.
- No period target was specified, but Contemporary remains empty.

---

## 5. Recommendation Simulation

Existing backend scoring, no weight changes, combined 128-work catalog.

`matching` means returned items satisfying the selected category; fallback is not counted.

| Profile | Matching | Returned | Fallback |
|---|---:|---:|---|
| Abstract Art + Painting | **1** | 20 | no |
| Cubism + Painting | **2** | 20 | no |
| Surrealism + Painting | **0** | 20 | no |
| Contemporary Art + Painting | **0** | 20 | no |
| Abstract theme + Painting | **1** | 20 | no |
| Digital Art | **0** | 20 | yes |
| Impressionism only | 16 | 20 | yes |
| Post-Impressionism only | 19 | 20 | yes |
| Expressionism only | 5 | 20 | yes |
| Baroque only | 20 | 20 | no |
| Renaissance only | 15 | 20 | yes |
| Nature theme | 20 | 20 | no |
| Portrait theme | 20 | 20 | no |
| Architecture theme | 20 | 20 | no |
| Landscape theme | 20 | 20 | no |
| Mythology theme | 5 | 20 | yes |
| Everyday Life theme | 5 | 20 | yes |
| Painting type | 20 | 20 | no |
| Photography type | 20 | 20 | no |
| Sculpture type | 17 | 20 | yes |
| Drawing type | 20 | 20 | no |
| Printmaking type | 20 | 20 | no |

The combination results expose the painting-specific gap clearly: Cubism has four total works but only two paintings; Abstract Art and Abstract theme each have only one painting.

---

## 6. Digital Art Product Decision

### Evidence

- No public-domain Digital Art candidates were verified in AIC, CMA, or Met.
- Smithsonian’s API was inaccessible without credentials/verification.
- Rijksmuseum/NGA did not yield a verified candidate path.
- A digital print or photograph cannot be relabelled as Digital Art without fabrication.
- The existing `digital_art` option therefore produces **zero matching recommendations** and falls back to unrelated works.

### Alternatives

**A. Keep Digital Art, mark it future/unavailable for recommendations.**

- Honest status label.
- Keeps the canonical identifier and future schema compatibility.
- Requires onboarding/profile UI copy or disabled-state work.
- The option should not be selectable as an active preference until content exists.

**B. Temporarily remove Digital Art from selectable onboarding options.**

- Prevents users from choosing a preference with no content.
- Requires an onboarding/preferences source change.
- Backend enum can remain for future re-enablement.

### Recommendation

For this release, **B is the cleaner product decision** unless removing the option creates migration/UI complications. If removal is disruptive, use **A** with an explicit “coming soon / not yet available for recommendations” state.

Neither alternative was implemented. This requires separate product and code approval.

---

## 7. Validation

Phase 14B tests:

```text
data/tests/test_phase14b_staging.py
4 tests passed
```

Full data suite:

```text
163 passed
```

Checks include:

- Phase 14B staging remains empty because no candidate passed verification
- Phase 14 staging preserved: 8 works, all CC0 and CMA-hosted
- Combined count 128 and painting count 49
- Cubism 4 total / 2 paintings
- Abstract Art 1 total / 1 painting
- Surrealism, Contemporary Art, Digital Art = 0
- Abstract theme 2 total / 1 painting
- No AIC image host in staging

Phase 14 image checks remain valid:

```text
8/8 staged images: HTTP 200 image/jpeg
```

---

## 8. Remaining Unsupported Categories

- Surrealism — no eligible public-domain/open-access candidates verified
- Contemporary Art — same
- Digital Art — same; product decision required
- Cubism — 4 total / 2 paintings; one short and two paintings short of a painting-first target
- Abstract Art — 1 total / 1 painting
- Abstract theme — 2 total / 1 painting
- Contemporary period — 0

No duplicate documents, inaccurate tags, or fabricated licences were used to close these gaps.

---

## 9. Final Verdict

**BLOCKED — extended research produced zero new eligible artworks; Phase 14’s eight-work proposal remains the safe maximum available from the verified public-domain sources.**

No production Firestore, Auth, profile, interaction, rules, indexes, Render, R2, billing, deployment, or app/backend source changes were made. The Phase 14B staging datasets are empty by design.
