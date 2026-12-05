# Phase 13C — Abstract Painting Preference Audit

**Date:** 5 December 2026  
**Mode:** Read-only production and code audit  
**Verdict:** **PASS — root cause established**

---

## 1. Executive Summary

The preference **was saved correctly**, and the identifiers match the Flutter/backend vocabularies.

The production catalog simply has almost no abstract/cubist works, and **no abstract paintings at all**:

```text
Artworks:                     120
Paintings:                     45
artMovement == abstract_art:    0
artMovement == cubism:          0
Theme == abstract:              1 (a drawing, not a painting)
Paintings with abstract theme:  0
Paintings with abstract_art:    0
```

The backend returned 20 recommendations, all paintings, with **zero** abstract-art or abstract-theme works. The phone’s For You page confirms the same: cards are labeled `PAINTING` and `Matches type: painting`, with no abstract works.

This is primarily a **catalog-coverage problem (D)**, combined with a product-label ambiguity: “Abstract Painting” is not a single onboarding option; it is a combination of movement/theme and artwork type.

---

## 2. Production Profile Evidence

The newest production profile (created **2026-12-05 16:15:37Z**) has:

```text
onboardingCompleted: true
movements:            ['cubism', 'abstract_art']
artworkTypes:         ['painting']
colors:               []
themes:               ['abstract']
periods:              []
version:              1
excludedTypes:        ['sculpture']
```

Identity, UID, and email are intentionally omitted.

This confirms:

- Abstract Art (`abstract_art`) was saved.
- Painting (`painting`) was saved.
- Abstract theme (`abstract`) was saved.
- Cubism was also saved.
- Sculpture was excluded.
- Onboarding completed.

There is **no identifier mismatch** between the saved values and the backend vocabularies: all values are valid.

The claim that “only Abstract Painting” was selected is not literally represented by a single onboarding option. The app’s onboarding has separate steps for:

- Movements: “Abstract Art” (`abstract_art`), “Cubism” (`cubism`)
- Artwork type: “Painting” (`painting`)
- Theme: “Abstract” (`abstract`)

---

## 3. Catalog Audit

Production/local canonical catalog counts (the migrated production catalog was already verified to match the source; these were also reproduced against production):

```text
Total artworks:                       120
Painting:                              45
Photography:                           20
Sculpture:                             15
Printmaking:                           20
Drawing:                               20

Artwork movement counts:
  baroque:                             20
  impressionism:                       16
  post_impressionism:                  19
  renaissance:                         15
  expressionism:                        5
  none:                                45
  cubism:                               0
  abstract_art:                         0

Theme counts:
  portrait:                            56
  architecture:                        20
  landscape:                           25
  nature:                              31
  everyday_life:                        3
  mythology:                            4
  abstract:                             1
```

The only abstract-tagged work is:

```text
ID: met_340612
Title: Head of an Apostle Surrounded by a Tongue of Fire and a Nimbus
Type: drawing
Movement: renaissance
Theme: abstract
Period: renaissance
```

It is not a painting, so the selected Painting preference and type-priority behavior will not surface it in For You.

---

## 4. Backend Recommendation Reproduction

Using the production catalog and the newest profile’s exact preferences/exclusions, the backend `recommend()` function returned:

```text
Candidate count:       120
Returned items:         20
Fallback used:      false
Returned types:        {'painting': 20}
Returned movements:    impressionism 4, none 4, baroque 6,
                       renaissance 4, post_impressionism 2
Returned themes:       landscape 4, architecture 2, portrait 15
Abstract-art items:     0
Abstract-theme items:   0
```

Because Painting is the only active preference category that matches any catalog records, every returned item is a non-abstract painting.

The app’s own For You page also showed:

- Alfred Sisley — `PAINTING`, `Matches type: painting`
- Amedeo Modigliani — `PAINTING`, `Matches type: painting`
- Anthony van Dyck — `PAINTING`, `Matches type: painting`

This is consistent with the backend result. The feed is not silently dropping abstract results: there are none in the recommendation response.

Limitation: no authenticated HTTP response body was captured by this agent; the exact backend function was reproduced over the production catalog/profile. The phone UI observation independently confirms the resulting feed.

---

## 5. Root Cause Matrix

| Candidate cause | Finding | Evidence |
|---|---|---|
| A. Preference not saved | **No** | Newest profile stores `abstract_art`, `painting`, `abstract`; onboarding complete |
| B. Identifier mismatch | **No** | Values match Flutter/backend vocabularies |
| C. Scoring weight too low | **Not primary** | Zero abstract/cubism catalog records; no scoring weight can surface nonexistent works |
| D. Too few matching works | **Yes, primary** | No abstract-art or cubism records; no abstract paintings |
| E. Flutter displays differently | **No evidence** | Phone feed matches backend categories; all painting/type-only |
| F. Onboarding/product-label ambiguity | **Yes, secondary** | “Abstract Painting” is a combination of movement/theme and type, not one option |

---

## 6. Minimal Proposed Fix

The primary fix is **catalog coverage**, not a code change:

1. Add a small curated set of genuine abstract/cubist **paintings** to the production catalog.
2. Ensure each has correct:
   - `artMovement`: `abstract_art` or `cubism`
   - `artworkType`: `painting`
   - `themes`: `abstract` where factually appropriate
   - source/license/attribution fields
3. Re-run backend recommendations for the test profile; abstract paintings should then score through movement/theme and be visible.

This requires a separately approved production data import. No catalog changes were made.

Secondary, optional product clarification:

- Onboarding should communicate that “Abstract” is a movement/theme and “Painting” is a medium, or provide a combined curated entry only if the data supports it.
- This would prevent users from expecting a single “Abstract Painting” option that does not exist.

No source or catalog change was implemented in this audit.

---

## 7. Confirmed Facts vs Assumptions

### Confirmed

- Newest production profile has abstract/painting/cubism/abstract-theme values and onboarding true.
- Catalog contains 0 abstract-art records, 0 cubism records, and 1 abstract-theme drawing.
- Backend recommendation reproduced with 20 paintings and zero abstract works.
- Phone For You UI displayed type-only painting matches.
- No likes/dislikes existed for the newest profile at read time.
- No production writes were made.

### Assumption

- The newest production profile is the test user’s profile. This is inferred from its 2026-12-05 creation time and matching preferences; identity was intentionally not inspected or printed.

---

## 8. Verdict

**PASS — the abstract preference was saved correctly; the catalog has no matching abstract/cubist paintings.**

The feed shows non-abstract paintings because Painting matches while Abstract Art/Cubism have zero catalog records.

No source changes, rebuilds, deployments, account changes, production writes, Firebase/Firestore changes, Render/R2 changes, or billing changes were made.
