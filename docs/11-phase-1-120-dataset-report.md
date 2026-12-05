# Phase 1 — Final 120-Artwork Dataset

**Status: validated. No Firebase import was performed.**

## Final counts

| Metric | Result |
|---|---:|
| Artworks | **120** |
| Artist documents | **29** |
| Public-domain records | **120 / 120** |
| CC0 records | **120 / 120** |
| Source attribution complete | **120 / 120** |
| Images checked | **120 / 120** |
| Images decoded successfully | **120 / 120** |
| Validation errors | **0** |
| Automated tests | **38 / 38 passed** |

## Artwork type distribution

| Type | Count |
|---|---:|
| Painting | 45 |
| Photography | 20 |
| Sculpture | 15 |
| Printmaking | 20 |
| Drawing | 20 |
| **Total** | **120** |

## Art movement distribution

| Movement | Count |
|---|---:|
| Baroque | 20 |
| Impressionism | 16 |
| Post-Impressionism | 19 |
| Renaissance | 15 |
| Expressionism | 5 |
| Unmapped (`null`) | 45 |
| **Total** | **120** |

The 45 unmapped records are mostly photography (20) and sculpture (15), plus
7 paintings and 3 drawings by artists whose movement is outside the controlled
vocabulary. Their movement is intentionally `null`; it was not forced into a
nearby category.

## Historical period distribution

| Period | Count |
|---|---:|
| 19th Century | 72 |
| Baroque | 23 |
| Renaissance | 15 |
| Modern | 10 |

## Artist diversity

- 29 canonical artists for 120 works, average **4.1 works per artist**.
- 23 of 29 artists have **3–5 works**.
- Maximum per artist: **10** (Rembrandt, after merging the duplicate identity).
- Distribution: 15 artists with 5 works, 4 with 4, 4 with 3, 2 with 2, 3 with 1, and 1 with 10.
- The three single-work artists are sculptors where the Met public-domain pool
  has limited depth (Canova, Verrocchio, Pigalle). The two-work artists are
  Boudin and Callot.
- The two Rembrandt display-name records were merged under `artist_rembrandt`
  because they share Met source artist ID `162297`. The five print works and
  five painting works now have ten works under that canonical artist.

## Provenance and identity corrections

- `sourceArtistId` is taken from the Met Object API
  `constituents[].constituentID`, not the raw CSV `Constituent ID`. The raw CSV
  values disagree with the Object API for 118/120 artworks.
- The Whistler artist record now uses source artist ID `162723`.
- `met_13008` now uses source artist ID `162723` and preserves
  `sourceArtistRole: "Former Attribution"`. It must not be presented as an
  unqualified confirmed Whistler attribution.
- `met_239479` now uses source artist ID `163344` and preserves
  `sourceArtistRole: "Maker"`.
- The duplicate Rembrandt artist records were merged under `artist_rembrandt`
  (`sourceArtistId: "162297"`). The five print works and five painting works
  now share that canonical artist ID; the artist count is **29**.
- Artwork-level `artist` display strings are preserved as museum attribution
  labels and are not forced to equal the canonical artist name.

## Missing metadata

| Field | Missing |
|---|---:|
| Description | 120 |
| Creation date | 4 |
| Art movement | 45 |
| Historical period | 0 |
| Credit line | 0 |
| Image URL | 0 |
| License | 0 |
| Source URL | 0 |
| Colors | 0 |
| Themes | 0 |

The four missing creation dates are Rembrandt paintings where the object API
does not provide a date string. Their broad Baroque period is still supported
by the object's begin/end dates. Descriptions are null because the Met API does
not provide curatorial text; nothing was invented.

## Image and rights validation

The independent validator:

- requested all 120 image URLs,
- confirmed an image content type,
- downloaded and decoded all 120 images with Pillow,
- confirmed all image URLs use HTTPS on `images.metmuseum.org`,
- confirmed all source URLs use HTTPS on `www.metmuseum.org`,
- confirmed `isPublicDomain == true` for every record,
- confirmed `license == "CC0"` for every record,
- confirmed source museum, source URL, credit line, and image URL are present
  for every record.

Result: **120/120 images valid, 120/120 decoded, 0 errors.**

## Source coverage and movement gap

The Met Open Access CSV contains:

- 503,378 rows,
- 260,481 public-domain rows,
- 5,393 rows for the reviewed artist mapping,
- 2,050 rows eligible under type/date/theme rules.

Under the reviewed mapping, coverage for the four requested modern movements is:

| Movement | Met eligible rows |
|---|---:|
| Cubism | **0** |
| Surrealism | **0** |
| Abstract Art | **0** |
| Contemporary Art | **0** |

A direct tag search found 29 public-domain rows containing an “Abstraction”
tag, but they are not reliable movement labels for this vocabulary: examples
include Futurist, Vorticist, ornamental, and 19th-century design drawings.
They were not forced into Abstract Art. There were zero public-domain tag
matches for Cubism, Surrealism, or Contemporary.

This is a **source coverage limitation**, not a pipeline failure.

## Alternative sources investigated

### Art Institute of Chicago API

The API is reachable and provides `is_public_domain`, `style_titles`,
`classification_titles`, and IIIF images. A spot check found:

- **2 public-domain Cubism works** by Marsden Hartley
  (`65920` *Provincetown*, `65940` *Still Life No. 3*).
- **0 public-domain Surrealism works** in the first 100 search results.
- **4 public-domain “contemporary” search results**, but none carried a
  reliable Contemporary Art movement label.
- Abstract results were sparse and mostly misclassified non-modern objects.

AIC can supply a small Cubism supplement, but it cannot fill a complete
Cubism/Surrealism/Contemporary program on its own.

### Recommended alternatives

1. **Art Institute of Chicago API** — add the two documented Hartley Cubist
   works and continue a style-filtered search. Best next step for a small,
   rights-cleared Cubism supplement.
2. **Smithsonian Open Access** — CC0 images and broad collections; needs a
   dedicated metadata/rights mapping and is a candidate for modern/abstract
   coverage.
3. **Wikimedia Commons / Wikidata** — useful for specific artists and
   movements, but every file needs individual license verification. Do not
   bulk-import without a rights audit.
4. **Europeana** — rights statements are available, but API access and
   normalization add work.
5. **Commissioned independent artists** — the most reliable route for
   Contemporary Art and Digital Art. Use written permission and clear
   attribution.

Do not use rights-restricted images merely because they are technically
reachable. Do not fabricate movement labels to fill these categories.

## Validation artifacts

- [Dataset summary](../data/reports/dataset_summary.md)
- [Contract validation report](../data/reports/dataset_contract_validation.json)
- [Generation report](../data/reports/dataset_validation_report.json)
- [Source coverage report](../data/reports/source_coverage.json)
- [Artwork CSV](../data/curated/artworks.csv)
- [Artwork JSON](../data/curated/artworks.json)
- [Artist CSV](../data/curated/artists.csv)
- [Artist JSON](../data/curated/artists.json)

## Reproduction

```powershell
data/.venv/Scripts/python.exe data/scripts/select_met_sample.py --limit 600 --max-per-artist 12
data/.venv/Scripts/python.exe data/scripts/build_sample.py `
  --limit 120 --minimum 120 --max-per-artist 5 `
  --target "painting=45,photography=20,sculpture=15,printmaking=20,drawing=20" `
  --artworks-csv data/curated/artworks.csv `
  --artworks-json data/curated/artworks.json `
  --artists-csv data/curated/artists.csv `
  --artists-json data/curated/artists.json `
  --report data/reports/dataset_validation_report.json
data/.venv/Scripts/python.exe data/scripts/validate_dataset.py `
  --csv data/curated/artworks.csv --json data/curated/artworks.json `
  --artists data/curated/artists.json --check-images `
  --min-count 120 --max-count 120
data/.venv/Scripts/python.exe data/scripts/report_sample.py `
  --artworks data/curated/artworks.json --artists data/curated/artists.json `
  --report data/reports/dataset_validation_report.json `
  --out data/reports/dataset_summary.md --title "ArtTaste Dataset Summary" `
  --expected-count 120
```

## Limitations

- No Cubism, Surrealism, Abstract Art, Contemporary Art, or Digital Art records.
- 45 records have `null` movement by design.
- 120 descriptions are null.
- Color tags are approximate visual heuristics, not verified art-historical
  metadata.
- Four Rembrandt paintings have no object date string; their period is derived
  from the object's date range.
- The dataset is Met-only. The documented AIC/Smithsonian/Commons alternatives
  are recommendations for a separate source-expansion phase.
- No Firebase import or Android app changes were made in this phase.
