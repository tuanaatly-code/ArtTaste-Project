# Phase 1 — Validated 20-Artwork Sample

**Status: complete. Superseded by the final 120-artwork dataset.**

See [Phase 1 — Final 120-Artwork Dataset](11-phase-1-120-dataset-report.md) for
the expanded result. No Firebase writes were performed.

The sample pipeline is reproducible and independent of Flutter and Firebase. The
full record table and generated summary are in
[`data/reports/sample_summary.md`](../data/reports/sample_summary.md).

## Result

| Check | Result |
|---|---|
| Accepted artworks | **20** |
| Artist documents | **14** |
| Public-domain records | **20 / 20** |
| Image URLs validated | **20 / 20** |
| Images decoded successfully | **20 / 20** |
| Source attribution present | **20 / 20** |
| CSV/JSON consistency | **pass** |
| Controlled vocabulary validation | **pass** |
| Automated contract tests | **23 / 23 pass** |
| Duplicate IDs | **0** |
| Validation failures | **0** |
| Skipped for artist diversity | **5** |
| Firebase writes | **0** |

## Composition

### Artwork types

- painting: 7
- photography: 3
- sculpture: 3
- printmaking: 4
- drawing: 3

### Movements

- baroque: 4
- impressionism: 3
- post_impressionism: 3
- renaissance: 2
- expressionism: 1
- unmapped: 7

Photography and sculpture deliberately carry `null` movement. The agreed
movement vocabulary is painting-centric; an artist-level label would overstate
the metadata.

### Periods

- 19th_century: 13
- baroque: 4
- renaissance: 2
- modern: 1

### Themes

- portrait: 9
- nature: 5
- architecture: 4
- landscape: 2
- mythology: 2
- everyday_life: 1

## Validation rules exercised

The independent validator checked:

1. Required fields: title, artist, artist ID, image URL, artwork type, source
   museum, source URL, and source object ID.
2. `artworkId` format `met_<objectID>`.
3. Numeric source object and artist IDs.
4. HTTPS image URLs on `images.metmuseum.org`.
5. HTTPS source URLs on `www.metmuseum.org`.
6. `isPublicDomain == true`.
7. `license == "CC0"`.
8. Controlled values for type, movement, period, colors, and themes.
9. At least one color tag and one verified theme tag.
10. Unique artwork IDs and Met object IDs.
11. Artist references exist for every artwork.
12. CSV and JSON agree.
13. Every image returns an image content type.
14. The object API confirms public-domain status.
15. The sample contains 15–20 records.

## Data-quality issues found and fixed

### Artist lifespan mistaken for artwork date

The Met object API can return the artist's lifespan in `objectBeginDate` /
`objectEndDate`. For Nicolas Poussin's *Bacchanal*, the API returns 1594–1665,
while the object itself is dated **ca. 1635–36**. Deriving the period from
`objectBeginDate` produced an incorrect `renaissance` period.

The pipeline now:

- prefers an explicit four-digit year in `objectDate`,
- falls back to begin/end only when both map to the same broad period,
- rejects movement/date inconsistencies.

Result: *Bacchanal* is correctly `baroque` / `baroque`.

### Overstated movement labels

An artist-level movement is not sufficient to label a photograph or sculpture
as Impressionist. The pipeline now leaves movement `null` for photography,
sculpture, and digital art unless a future per-artwork source proves otherwise.

### Sample composition

The first build was dominated by prints and drawings because candidates were
selected by movement alone. The pipeline now uses explicit type quotas and
artist-diversity limits. The accepted sample contains 7 paintings, 3
photographs, 3 sculptures, 4 prints, and 3 drawings.

## Known limitations

- **No Cubism, Surrealism, Abstract Art, Contemporary Art, or Digital Art** was
  accepted. Public-domain Met records for the reviewed artists were not
  available with the required image, date, and theme metadata.
- **Descriptions are null.** The Met API does not provide curatorial text for
  these records. Nothing was invented.
- **Color tags are heuristics.** They are deterministic visual classifications,
  not curatorial facts.
- **Credit lines are preserved**, but some records may have no description.
- The sample is not representative of the full 120-work catalog. It proves the
  contract and validation process.

## Reproducibility

The pipeline is rerunnable:

```powershell
data/.venv/Scripts/python.exe data/scripts/select_met_sample.py --limit 120 --max-per-artist 12
data/.venv/Scripts/python.exe data/scripts/build_sample.py --limit 20 --minimum 15
data/.venv/Scripts/python.exe data/scripts/validate_dataset.py --check-images
data/.venv/Scripts/python.exe data/scripts/report_sample.py
```

Object JSON and images are cached under `data/raw/`. Curated CSV/JSON and
reports are committed; raw downloads are not.

## Firebase readiness

- `data/curated/artworks_sample.json` and `artists_sample.json` are the future
  import payloads.
- `seed_firestore.py` performs a dry run without Firebase.
- The Firebase Emulator Suite is not running and no Firestore writes were made.
- The Android emulator is unrelated to the Firebase Emulator Suite.

## Expansion to 120

1. Add more reviewed artists to `data/curated/artist_movements.csv`.
2. Increase candidate selection:
   ```powershell
   data/.venv/Scripts/python.exe data/scripts/select_met_sample.py --limit 500 --max-per-artist 12
   ```
3. Build 120 with explicit type targets:
   ```powershell
   data/.venv/Scripts/python.exe data/scripts/build_sample.py `
     --limit 120 --minimum 120 `
     --target "painting=45,photography=20,sculpture=15,printmaking=20,drawing=20"
   ```
4. Run validation with image checks.
5. Review the report and a manual sample.
6. Document any movement/type gaps rather than inventing metadata.
7. Import only after the Firebase integration phase is ready.

## Next decision

The sample is ready for review. If approved, the next Phase 1 step is expanding
the same pipeline to 120 artworks. Firebase Authentication and Firestore
integration remain a separate phase.
