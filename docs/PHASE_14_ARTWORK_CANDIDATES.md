# Phase 14 — Artwork Candidate Report

**Date:** 5 December 2026  
**Status:** Staging proposal only — no production import

---

## 1. Summary

Eight artworks are proposed in `data/curated/staging/phase14_artworks.json`.

| Added category | Additions | Result |
|---|---:|---|
| Cubism | 4 | 4/5 — still below target |
| Abstract Art | 1 | 1/5 — still below target |
| Mythology theme | 1 | 5/5 — target met |
| Everyday Life theme | 2 | 5/5 — target met |
| Abstract theme | 1 | 2/5 — still below target |

New artists: **7**. Existing artist reused: **Antonio Canova**.

All eight images are from the **Cleveland Museum of Art Open Access** collection, with `share_license_status: CC0`. All eight image URLs returned HTTP 200 `image/jpeg`.

---

## 2. Proposed Artworks

### cma_164630 — Night Café

| Field | Value |
|---|---|
| Artist | Louis Marcoussis |
| Date | c. 1923 |
| Type | Painting |
| Movement | Cubism |
| Theme | — |
| Period | Modern |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/2006.139 |
| Image | https://openaccess-cdn.clevelandart.org/2006.139/2006.139_web.jpg |
| Rights | CC0; `share_license_status: CC0` |
| Credit | Given in loving memory of W. Chave and Mary Tyler McCracken by their daughters |
| Evidence | CMA description: “Following Cubist principles, this painting depicts a table from multiple perspectives.” |

### cma_146806 — Rooster (Gallic Cock)

| Field | Value |
|---|---|
| Artist | Raymond Duchamp-Villon |
| Date | 1916 (plaster), cast 1919 |
| Type | Sculpture |
| Movement | Cubism |
| Theme | — |
| Period | Modern |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/1972.227 |
| Image | https://openaccess-cdn.clevelandart.org/1972.227/1972.227_web.jpg |
| Rights | CC0 |
| Credit | Bequest of Lucia McCurdy McBride |
| Evidence | CMA description: “A pioneer of Cubist sculpture…” |

### cma_715339 — Still Life

| Field | Value |
|---|---|
| Artist | María Blanchard |
| Date | c. 1916 |
| Type | Painting |
| Movement | Cubism |
| Theme | — |
| Period | Modern |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/2026.37 |
| Image | https://openaccess-cdn.clevelandart.org/2026.37/2026.37_web.jpg |
| Rights | CC0 |
| Credit | Partial purchase from the J. H. Wade Fund and partial gift of Mr. and Mrs. Maurice Saltzman, by exchange |
| Evidence | CMA description: “The Spanish artist María Blanchard worked in Paris as a Cubist between 1916 and 1919.” |

### cma_142692 — Marcelle la Blonde

| Field | Value |
|---|---|
| Artist | Juan Gris |
| Date | 1921 |
| Type | Printmaking |
| Movement | Cubism |
| Theme | — |
| Period | Modern |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/1966.411 |
| Image | https://openaccess-cdn.clevelandart.org/1966.411/1966.411_web.jpg |
| Rights | CC0 |
| Credit | Gift of Fifty Members of The Print Club of Cleveland on the Occasion of the Fiftieth Anniversary |
| Evidence | Work by canonical Cubist Juan Gris; CMA records it as a 1921 lithograph. No prose description is supplied by the API. |

### cma_143278 — Composition with Red, Yellow, and Blue

| Field | Value |
|---|---|
| Artist | Piet Mondrian |
| Date | 1927 |
| Type | Painting |
| Movement | Abstract Art |
| Theme | Abstract |
| Period | Modern |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/1967.215 |
| Image | https://openaccess-cdn.clevelandart.org/1967.215/1967.215_web.jpg |
| Rights | CC0 |
| Credit | Contemporary Collection of The Cleveland Museum of Art |
| Evidence | CMA description: Mondrian “completely abandoned the representation of natural appearances,” limiting himself to rectangles and primary colors in “abstract compositions.” |

Colors assigned from the museum description: `warm` (red/yellow), `cool` (blue), `neutral` (black/white).

### cma_143775 — Terpsichore Lyran (Muse of Lyric Poetry)

| Field | Value |
|---|---|
| Artist | Antonio Canova (existing artist record) |
| Date | 1816 |
| Type | Sculpture |
| Movement | — |
| Theme | Mythology |
| Period | 19th Century |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/1968.212 |
| Image | https://openaccess-cdn.clevelandart.org/1968.212/1968.212_web.jpg |
| Rights | CC0 |
| Credit | Leonard C. Hanna Jr. Fund |
| Evidence | CMA description: “In Greek mythology, Terpsichore was one of the nine Muses…” |

### cma_93015 — The Park-Winter

| Field | Value |
|---|---|
| Artist | Leon Kroll |
| Date | 1923 |
| Type | Painting |
| Movement | — |
| Theme | Everyday Life |
| Period | Modern |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/1923.1339 |
| Image | https://openaccess-cdn.clevelandart.org/1923.1339/1923.1339_web.jpg |
| Rights | CC0 |
| Credit | Hinman B. Hurlbut Collection |
| Evidence | CMA description: scenes of “everyday urban life”; ice skaters in Central Park. |

### cma_124115 — Two Bohemian Peasants in Half-Length

| Field | Value |
|---|---|
| Artist | Roelant Savery |
| Date | c. 1600 |
| Type | Drawing |
| Movement | — |
| Theme | Everyday Life |
| Period | Baroque |
| Museum | The Cleveland Museum of Art |
| Source record | https://clevelandart.org/art/1945.114 |
| Image | https://openaccess-cdn.clevelandart.org/1945.114/1945.114_web.jpg |
| Rights | CC0 |
| Credit | Purchase from the J. H. Wade Fund |
| Evidence | CMA description: observational drawings of “farmers, market vendors, and other everyday people.” |

---

## 3. New Artist Records

| Artist ID | Name | Source artist ID | Type |
|---|---|---|---|
| `artist_louis_marcoussis` | Louis Marcoussis | 34885 | individual |
| `artist_raymond_duchamp_villon` | Raymond Duchamp-Villon | 18963 | individual |
| `artist_maria_blanchard` | María Blanchard | 715332 | individual |
| `artist_juan_gris` | Juan Gris | 2151 | individual |
| `artist_piet_mondrian` | Piet Mondrian | 3204 | individual |
| `artist_leon_kroll` | Leon Kroll | 14223 | individual |
| `artist_roelant_savery` | Roelant Savery | 12953 | individual |

Antonio Canova already exists as `artist_antonio_canova`; his CMA source artist ID is `5801`, but no duplicate artist record was created.

---

## 4. Candidates Rejected or Deferred

### AIC Cubism records

AIC shows three public-domain Cubism records and one abstract-style record. They were not staged because:

- Image HEAD without `AIC-User-Agent`: **403 Forbidden**
- Image HEAD with the required header: **200**
- The Flutter image client does not send the required AIC header.
- An app-compatible image would require an approved client change or rehosting; neither is part of this phase.

### AIC abstract/mythology/everyday candidates

AIC has suitable public-domain subject records, but the same AIC image restriction applies. They cannot be used as directly rendered app images without a fix.

### AIC Surrealism, Contemporary, Digital

AIC public-domain exact-style counts were:

```text
Surrealism:    0
Contemporary:  0
Digital:       0
```

### CMA Surrealism / Contemporary / Digital

CMA searches did not produce exact public-domain records for these categories. The broad “Surrealism”/“contemporary” text matches were unrelated works and were not relabelled.

### Vorticism / Cubism-adjacent works

CMA’s `Illustration (Typhoon)` by Edward Wadsworth is Vorticist, not Cubist. It was excluded from the Cubism count rather than mislabelled.

---

## 5. Exact Proposed Additions

```text
ARTWORK ID          MOVEMENT        TYPE          THEME(S)
cma_164630          cubism          painting      —
cma_146806          cubism          sculpture     —
cma_715339          cubism          painting      —
cma_142692          cubism          printmaking   —
cma_143278          abstract_art    painting      abstract
cma_143775          —               sculpture     mythology
cma_93015           —               painting      everyday_life
cma_124115          —               drawing       everyday_life
```

No production import was performed. No production Firestore document, Auth account, profile, interaction, rule, index, Render setting, R2 object, or billing setting was changed.

---

## 6. Result

**PARTIAL — eight safe, verifiable additions prepared; Cubism, Abstract Art, Surrealism, Contemporary Art, Digital Art, and Abstract theme remain below their 5-work targets.**

The blockers are licensing/image-rights and taxonomy accuracy, not an absence of effort or an application bug.
