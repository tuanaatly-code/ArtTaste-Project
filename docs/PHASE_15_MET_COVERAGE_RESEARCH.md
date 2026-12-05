# Phase 15 — Met Open Access Coverage Research

**Date:** 5 December 2026  
**Source:** The Metropolitan Museum of Art Collection API v1.1 + official Open Access CSV  
**Status:** 9 verified painting additions; production import completed separately

---

## 1. Method

- Verified the current official API documentation at `https://metmuseum.github.io/`.
- Used the new paginated endpoint `/public/collection/v1.1/search`, not `/v1/search`.
- Verified each object through `/public/collection/v1/objects/{id}`.
- Used the official Open Access CSV already present locally for bulk tag enumeration.
- Checked `isPublicDomain == true`, non-empty `primaryImage`, painting classification, image HTTP response, and explicit tag/title evidence for themes.
- Did not classify a work into a modern movement solely from visual appearance or artist lifespan.

The requested movement searches produced no eligible public-domain modern paintings. The Met review therefore focused on underrepresented **theme painting** coverage: Mythology and Everyday Life. A work with an abstract theme is not labelled Abstract Art.

---

## 2. Verified Additions

| ID | Title | Artist | Date | Theme | Source |
|---|---|---|---|---|---|
| `met_209261` | Rape of Proserpine | Pinturicchio | ca. 1509 | Mythology | https://www.metmuseum.org/art/collection/search/209261 |
| `met_436279` | The Three Graces | William Etty | — | Mythology | https://www.metmuseum.org/art/collection/search/436279 |
| `met_436809` | The Sorrow of Telemachus | Angelica Kauffmann | 1783 | Mythology | https://www.metmuseum.org/art/collection/search/436809 |
| `met_847023` | The Return of Persephone | Frederic, Lord Leighton | ca. 1890–91 | Mythology | https://www.metmuseum.org/art/collection/search/847023 |
| `met_37953` | Vishnu as Varaha, the Boar Avatar, Slays Banasur | Unidentified artist (India, Punjab Hills, Guler) | ca. 1800 | Mythology | https://www.metmuseum.org/art/collection/search/37953 |
| `met_64872` | Scenes of the Four Seasons in Kyoto | Genki (Komai Ki) | 1778 | Everyday Life | https://www.metmuseum.org/art/collection/search/64872 |
| `met_436725` | Grandmother's Treasure | Jozef Israëls | — | Everyday Life | https://www.metmuseum.org/art/collection/search/436725 |
| `met_437636` | Domestic Scene | German Painter | — | Everyday Life | https://www.metmuseum.org/art/collection/search/437636 |
| `met_437968` | Landscape with Peasants at a Fountain | Francesco Zuccarelli | 1730s | Everyday Life | https://www.metmuseum.org/art/collection/search/437968 |

All are:

- `isPublicDomain: true`
- CC0 Open Access images
- `classification` containing Paintings
- Image HEAD returns HTTP 200 `image/jpeg`
- Staged with the Met object URL, credit line, artist, date, and source object ID

### Evidence used

- **Mythology:** explicit tags `Mythology`, `Greek Mythology`, or the Vishnu/Hinduism subject record; titles identify the mythic subject.
- **Everyday Life:** explicit tags `Daily Life` or `Genre Scene`; CMA-style theme mapping is not used here.
- **Artwork type:** all `Paintings`; no sculpture or print was counted as a painting.
- **Movement:** left `null`. Met tags/periods do not support assigning Abstract Art, Cubism, Surrealism, Contemporary Art, or Expressionism to these works.

### Rejected examples

| Candidate | Reason |
|---|---|
| `met_437072` Tavern Scene | Met credits “Copy after Gabriël Metsu”; excluding avoids misattributing the copy to Metsu. |
| `met_187140` Bucolic scene… | Classification is Glass-Painted, not a painting. |
| `met_436702` Temptation of Saint Anthony | Tags are Mythical Creatures/Saint Anthony, not the Mythology theme. |
| `met_37954`, `met_37971`, `met_38024` | Titles/artist attribution absent or too weak for a clean staged record. |
| Modern movement search results | No public-domain painting records with reliable movement tags; not forced into a movement. |

---

## 3. Effect on Coverage

| Category | Before Phase 15 | After Phase 15 | Paintings after |
|---|---:|---:|---:|
| Total artworks | 135 | **144** | **62** |
| Artists | 40 | **49** | — |
| Mythology | 5 | **10** | **5** |
| Everyday Life | 5 | **9** | **5** |

Met improved painting-specific theme coverage without changing any movement taxonomy.

Abstract Art, Cubism, Surrealism, Contemporary Art, Digital Art, and Contemporary period were not filled by Met.

---

## 4. Verification

- 9/9 image URLs returned HTTP 200 `image/jpeg`.
- 9 unique IDs; no collisions with production or Phase 14/14C.
- 9 new artist records; all artwork artist references resolve.
- Official Met object URLs and credit lines preserved.
- Staged records use CC0 and public-domain flags.
- No production writes were made during research.

Full matrix: [PHASE_15_COVERAGE_MATRIX.json](PHASE_15_COVERAGE_MATRIX.json).

---

## 5. Verdict

**PASS for the 9 Met painting additions and their validation.**  
**Met alone does not close the movement/type gaps.** Those remaining gaps are handled by onboarding availability rather than inaccurate tagging.
