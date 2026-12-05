# Dataset Pipeline

The dataset pipeline is independent of Flutter and Firebase. It validates the
artwork metadata, images, attribution, and licenses before anything is
imported into Firestore.

## Android emulator vs Firebase Emulator Suite

These are different tools:

| Name | Purpose |
|---|---|
| **Android emulator** | Runs the Flutter app on a virtual Android device. |
| **Firebase Emulator Suite** | Runs local Firebase services such as Auth and Firestore. |

The dataset scripts do **not** need either one. The Firestore import script can
write to the **Firebase Emulator Suite** later, after Firebase is configured.
It never talks to the Android emulator.

## Final dataset

The validated dataset contains **120 public-domain artworks** from **29 canonical artists**:

- 45 paintings
- 20 photographs
- 15 sculptures
- 20 prints
- 20 drawings

All 120 image URLs were fetched and decoded. All records are public domain, use
the Met image CDN, preserve the original Met object ID and artist attribution,
and carry a CC0 license. No Firebase writes were performed.

Detailed results:

- [Final dataset report](../../docs/11-phase-1-120-dataset-report.md)
- [`data/reports/dataset_summary.md`](../reports/dataset_summary.md)
- [`data/reports/dataset_contract_validation.json`](../reports/dataset_contract_validation.json)
- [`data/reports/dataset_validation_report.json`](../reports/dataset_validation_report.json)
- [`data/reports/source_coverage.json`](../reports/source_coverage.json)

## Sample history

The earlier 20-artwork sample remains in the repository as a review artifact:

- 7 paintings
- 3 photographs
- 3 sculptures
- 4 prints
- 3 drawings

Sample reports:

- [`data/reports/sample_summary.md`](../reports/sample_summary.md)
- [`data/reports/sample_validation_report.json`](../reports/sample_validation_report.json)
- [`data/reports/sample_contract_validation.json`](../reports/sample_contract_validation.json)

## Source

Primary source: the Met Open Access CSV.

```text
https://media.githubusercontent.com/media/metmuseum/openaccess/master/MetObjects.csv
```

The CSV is about 341 MB and is stored in `data/raw/`, which is ignored by git.
The Met object API supplies the image URL and confirms public-domain status for
each selected object.

## Reproducible pipeline

Run from the repository root.

### 1. Install the data dependencies

Use a dedicated virtual environment so the data pipeline does not depend on
the Flutter or recommendation-service environments.

```powershell
python -m venv data/.venv
$env:UV_CACHE_DIR = "tools/uv-cache"
uv pip install --python data/.venv/Scripts/python.exe -r data/scripts/requirements.txt
```

### 2. Download the CSV

```powershell
python -c "import urllib.request; urllib.request.urlretrieve('https://media.githubusercontent.com/media/metmuseum/openaccess/master/MetObjects.csv', 'data/raw/MetObjects.csv')"
```

### 3. Select candidates

```powershell
data/.venv/Scripts/python.exe data/scripts/select_met_sample.py --limit 600 --max-per-artist 12
```

This filters:

- public-domain objects,
- records with a known artist in the reviewed movement mapping,
- supported artwork types,
- a derivable historical period,
- at least one verified theme tag,
- no rights-restriction marker.

It writes `data/raw/sample_candidates.json`.

### 4. Build the 120-artwork dataset

```powershell
data/.venv/Scripts/python.exe data/scripts/build_sample.py `
  --limit 120 --minimum 120 --max-per-artist 5 `
  --target "painting=45,photography=20,sculpture=15,printmaking=20,drawing=20" `
  --artworks-csv data/curated/artworks.csv `
  --artworks-json data/curated/artworks.json `
  --artists-csv data/curated/artists.csv `
  --artists-json data/curated/artists.json `
  --report data/reports/dataset_validation_report.json
```

This fetches or reuses cached Met object JSON and images, validates image
content, derives color tags, and writes the final dataset files.

The 20-artwork sample remains reproducible with:

```powershell
data/.venv/Scripts/python.exe data/scripts/build_sample.py --limit 20 --minimum 15
```

The default type targets for the sample are 7 paintings, 3 photographs,
3 sculptures, 4 prints, and 3 drawings.

Use `--refresh` only when you intentionally want to re-download cached objects
and images.

### 5. Validate the curated files independently

```powershell
data/.venv/Scripts/python.exe data/scripts/validate_dataset.py `
  --csv data/curated/artworks.csv `
  --json data/curated/artworks.json `
  --artists data/curated/artists.json `
  --check-images --min-count 120 --max-count 120 `
  --expected-artists 29 --require-source-role
```

This checks the CSV/JSON contract, enums, duplicate IDs, artist references,
image content/decoding, and optionally the live image URLs. It does not need
Firebase.

### 6. Generate the human-readable summary

```powershell
data/.venv/Scripts/python.exe data/scripts/report_sample.py `
  --artworks data/curated/artworks.json `
  --artists data/curated/artists.json `
  --report data/reports/dataset_validation_report.json `
  --out data/reports/dataset_summary.md `
  --title "ArtTaste Dataset Summary" --expected-count 120
```

This writes `data/reports/dataset_summary.md`.

### 7. Safe Firestore import

The importer defaults to the canonical files:

- `data/curated/artists.json` (29)
- `data/curated/artworks.json` (120)

#### Dry run — default and safe

```powershell
data/.venv/Scripts/python.exe data/scripts/seed_firestore.py
```

Dry-run behavior:

- validates both datasets completely before doing anything else,
- requires exactly 29 artists and 120 artworks,
- validates IDs, references, source IDs, source roles, licenses, public-domain
  flags, nullability, and the Rembrandt merge,
- prints counts, target paths, planned schema transformations, timestamp
  behavior, import order, and batch plan,
- does **not** import Firebase Admin, access ADC, or connect to Firestore.

Explicit paths may be supplied with `--artists` and `--artworks`; canonical
paths remain the defaults.

#### Emulator import — document only

Do not run this until the Emulator import is explicitly approved.

```powershell
$env:FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080"
data/.venv/Scripts/python.exe data/scripts/seed_firestore.py --emulator
```

Requirements:

- `--emulator` is explicit.
- `FIRESTORE_EMULATOR_HOST` is required.
- The emulator host is restricted to loopback only: `localhost`, `127.0.0.1`,
  or bracketed `[::1]`, with an explicit port. Remote/proxy hosts and production
  endpoints are rejected.
- The fixed demo project ID is `demo-arttaste`.
- A pre-existing Firebase Admin app is rejected; the importer never reuses an
  app that could have been initialized with ADC or a service account.
- The script uses explicit `AnonymousCredentials`; it never falls back to
  Application Default Credentials or a service-account key.
- Production import is **not implemented**.

Install the optional import dependency first:

```powershell
uv pip install --python data/.venv/Scripts/python.exe -r data/scripts/requirements-import.txt
```

#### Import behavior

- Document paths: `artists/{artistId}` and `artworks/{artworkId}`.
- Artists are imported first; artworks second.
- A valid existing `createdAt` is preserved exactly. Firestore returns
  timestamp fields as timezone-aware `DatetimeWithNanoseconds` values (UTC);
  timezone-naive Python datetimes are treated as invalid.
- If an existing document has a missing, null, naive, or invalid `createdAt`,
  the importer logs the repair and assigns a new server timestamp. It does not
  silently preserve an invalid value.
- New documents get server `createdAt` and `updatedAt`.
- Re-imports refresh `updatedAt` and do not duplicate documents.
- `schemaVersion: 1` is added to both collections.
- Factual fields and null values are preserved.
- Writes are chunked at **400 maximum per batch**.
- Partial/failed batches raise an error and produce a non-zero exit status; the
  importer does not report success after a failure.
- After writing, the importer verifies 29/120 counts, references, source IDs,
  schema versions, valid non-null timezone-aware timestamps, every artwork's
  exact canonical `sourceArtistRole`, nulls, artist source-ID uniqueness, and
  the exact Rembrandt identity:
  - `artist_rembrandt.sourceArtistId == "162297"`;
  - exactly the ten canonical Rembrandt artwork IDs, not merely a count of ten.
- The importer reads existing documents before writing batches. This read-then-
  write sequence is **not atomic**; a concurrent writer could establish a
  `createdAt` between the read and the batch commit. For this controlled
  Emulator import, no transaction is used. The Emulator should not be written
  concurrently during import.

No production import is implemented or authorized by this pipeline.

#### Cloudflare R2 image migration

`migrate_images_to_r2.py` is the future delivery-image migration path. It is
dry-run by default and does not modify the canonical dataset or Firestore.

```powershell
# Plan only: no download or upload
data/.venv/Scripts/python.exe data/scripts/migrate_images_to_r2.py `
  --report data/reports/r2-image-migration-report.json

# Commons pilot plan (15 rights-holder-confirmed candidates)
data/.venv/Scripts/python.exe data/scripts/migrate_images_to_r2.py `
  --artworks data/pilots/commons_contemporary_pilot.json `
  --report data/reports/commons-pilot-plan.json

# Explicit upload after R2 and source-image access are approved
$env:R2_ACCOUNT_ID = "<cloudflare-account-id>"
$env:R2_ACCESS_KEY_ID = "<r2-access-key>"
$env:R2_SECRET_ACCESS_KEY=<set-only-in-local-environment>
$env:R2_BUCKET = "<bucket-name>"
$env:R2_PUBLIC_BASE_URL = "https://<public-r2-host>"

data/.venv/Scripts/python.exe data/scripts/migrate_images_to_r2.py `
  --artworks data/pilots/commons_contemporary_pilot.json `
  --upload `
  --report data/reports/commons-pilot-report.json `
  --patch-output data/reports/commons-pilot-firestore-patch.json
```

Behavior:

- Met records retain their existing CC0/Public Domain and Met-host validation.
- Commons records require `sourceType=wikimedia_commons`, a Commons File page,
  an `upload.wikimedia.org` source image, `sourceFileId`, exact supported
  license, license URL, attribution, redistribution/commercial permission, and
  share-alike/adaptation metadata.
- Supports CC0, CC BY-SA 3.0, and CC BY-SA 4.0; NC/ND/unknown licenses are
  rejected for R2.
- Rejects non-image content, including HTTP 200 HTML/WAF pages.
- Decodes the image with Pillow before upload.
- Uses stable keys `artworks/{artworkId}.{extension}`.
- Verifies content type, length, and SHA-256 after upload.
- Skips an existing object with matching checksum/content type.
- Refuses to overwrite a different existing object unless
  `--overwrite-existing` is explicitly supplied.
- Emits a JSON report and an optional Firestore image patch containing the
  delivery URL, source URL, license, attribution, and source-neutral provenance.
- Never writes Firestore itself.

#### Wikimedia request policy and HTTP 429

Set a descriptive User-Agent with real operator contact information before
live Wikimedia retries:

```powershell
$env:R2_MIGRATION_USER_AGENT = "ArtTasteImageMigration/1.0 (mailto:you@example.org)"
```

The default identifies the migration tool but deliberately contains no invented
contact details. Wikimedia's User-Agent policy expects a contact method.

The downloader handles `429` as follows:

- captures `Retry-After` from the response;
- accepts delta-seconds and HTTP-date formats;
- does not use the ordinary rapid transient-retry schedule;
- stops immediately if `Retry-After` is missing or exceeds 120 seconds;
- if `Retry-After` is within 120 seconds, waits at least that long and retries
  once only;
- never retries a second `429` in the same run.

Transient timeouts and HTTP `500`, `502`, `503`, and `504` remain bounded by the
configured retry count with exponential backoff plus jitter. The JSON report
records `httpStatus`, `retryAfter`, `attempts`, and the final `error` for
failures. Existing image validation, checksum, provenance, stable-key,
no-overwrite, and R2 verification behavior is unchanged.

The canonical `imageUrl` remains the source/delivery URL until a reviewed
Firestore update uses the generated patch. `sourceImageUrl` preserves the
original image URL after delivery URLs move to R2. The Commons pilot manifest is
an image-migration manifest only; it lacks canonical `colors`, `themes`, and
some supported artwork-type mappings and must not be treated as a complete
Firestore import.

#### Commons canonical pilot adapter

`build_commons_canonical_pilot.py` converts the supported subset of the
Commons manifest into a separate, review-only canonical representation:

```powershell
data/.venv/Scripts/python.exe data/scripts/build_commons_canonical_pilot.py `
  --output tools/tmp/commons-canonical-dry-run.json
```

It excludes unsupported artwork types (currently Slava Ostap's two tape-art
records and Marie Hanlon's book/installation record), emits a deterministic
report, preserves license/attribution/provenance, leaves `colors`, `themes`,
and `artMovement` sparse, and does not fabricate `imageUrl`. It does not append
to the Met dataset or write Firestore.

#### Source-neutral Firestore import readiness

`import_catalog.py` validates a canonical `artworks`/`artists` report and can
optionally write it to the local `demo-arttaste` Firestore Emulator:

```powershell
# Local validation; no Firestore connection
data/.venv/Scripts/python.exe data/scripts/import_catalog.py `
  --catalog tools/tmp/commons-canonical-dry-run.json `
  --report tools/tmp/commons-import-plan.json

# Emulator read-only plan; identifies new vs existing documents
$env:ARTTASTE_FIREBASE_PROJECT_ID = "demo-arttaste"
$env:FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080"
Remove-Item Env:GOOGLE_APPLICATION_CREDENTIALS -ErrorAction SilentlyContinue
data/.venv/Scripts/python.exe data/scripts/import_catalog.py `
  --catalog tools/tmp/commons-canonical-dry-run.json `
  --emulator `
  --report tools/tmp/commons-import-plan-emulator.json
```

`--apply` is deliberately restricted to `--emulator`, `demo-arttaste`, a
loopback Firestore Emulator host, `AnonymousCredentials`, and no configured
`GOOGLE_APPLICATION_CREDENTIALS`. It writes artists before artworks, sets
server timestamps, and skips existing IDs without overwriting. It rejects
missing or Commons-original delivery URLs; the current 12 Commons records fail
that gate until R2 migration supplies valid `imageUrl` values.

The existing `seed_firestore.py` remains the Met importer and is unchanged.

#### Merging the R2 patch into the canonical pilot

`merge_r2_patch.py` applies an R2 migration patch to the 12-record Commons
catalog without overwriting either input:

```powershell
data/.venv/Scripts/python.exe data/scripts/migrate_images_to_r2.py `
  --artworks tools/tmp/commons-canonical-dry-run.json `
  --upload `
  --limit 1 `
  --report tools/tmp/commons-r2-one-report.json `
  --patch-output tools/tmp/commons-r2-one-patch.json

data/.venv/Scripts/python.exe data/scripts/merge_r2_patch.py `
  --catalog tools/tmp/commons-canonical-dry-run.json `
  --patch tools/tmp/commons-r2-one-patch.json `
  --output tools/tmp/commons-canonical-merged.json `
  --report tools/tmp/commons-merge-report.json

data/.venv/Scripts/python.exe data/scripts/import_catalog.py `
  --catalog tools/tmp/commons-canonical-merged.json `
  --report tools/tmp/commons-merged-import-plan.json
```

The merge matches exact `artworkId` values, updates only delivery and
provenance fields, preserves all artists and unrelated artwork fields, rejects
unknown IDs, duplicates, invalid/non-HTTPS/Commons delivery URLs, and
incomplete license/attribution patches, and writes only to `--output`. A
partial patch leaves the remaining records pending; a full 12-record patch
passes the importer's delivery-URL validation.

## Data fields

| Field | Meaning |
|---|---|
| `artworkId` | `met_<objectID>`; stable across runs |
| `sourceObjectId` | Original Met object ID |
| `sourceArtistId` | Met Object API `constituents[].constituentID` |
| `sourceArtistRole` | Exact Met constituent role: `Artist`, `Maker`, or `Former Attribution` |
| `title` | Museum title |
| `artist` | Museum artist display name |
| `artistId` | Stable curated name-slug used by Firestore |
| `imageUrl` | Met Open Access image URL |
| `description` | Null unless a verified description exists |
| `creationDate` | Museum object date string or null |
| `artMovement` | Reviewed controlled value or null |
| `artworkType` | Controlled value mapped from Met classification |
| `colors` | Heuristic visual tags |
| `themes` | Tags mapped from explicit Met tags |
| `historicalPeriod` | Controlled value derived from a known date or null |
| `sourceMuseum` | The Metropolitan Museum of Art |
| `sourceUrl` | Original Met object page |
| `creditLine` | Museum credit line or null |
| `license` | `CC0` for accepted public-domain records |
| `isPublicDomain` | Must be `true` |
| `isSponsored` | `false` for museum data |
| `metadataSource` | Where the metadata came from |

## Validation rules

1. `title`, `artist`, `artistId`, `imageUrl`, `artworkType`, `sourceMuseum`,
   `sourceUrl`, `sourceObjectId`, `sourceArtistId`, and `sourceArtistRole` are required for the final dataset.
2. `artworkId` must match `met_<digits>`.
3. `sourceObjectId` and `sourceArtistId` must be numeric when present.
4. `sourceArtistId` must come from the Met Object API constituent, not the raw CSV `Constituent ID`.
5. `sourceArtistRole` must be the exact Met role.
6. `imageUrl` must be HTTPS on `images.metmuseum.org`.
7. `sourceUrl` must be HTTPS on `www.metmuseum.org`.
8. `isPublicDomain` must be `true`.
9. `license` must be `CC0` for canonical records.
10. `artworkType`, `artMovement`, `historicalPeriod`, `colors`, and `themes`
    must use the controlled vocabulary.
11. `colors` must contain at least one tag.
12. `themes` must contain at least one verified tag for the sample.
13. Artwork and artist IDs must be unique; `sourceArtistId` must be unique across canonical artists.
14. Every artwork `artistId` must resolve; every artist must have at least one artwork.
15. Artwork `sourceArtistId` must match the referenced artist's `sourceArtistId`.
16. The final dataset must contain 120 artworks and 29 artists.
17. The image must return an image content type and decode successfully.
18. The object API must also confirm `isPublicDomain == true`.
19. `historicalPeriod` must be consistent with `artMovement`, and the artwork
    date must not be an obvious anachronism for the movement.
20. Missing movement, period, credit line, or description stays null; it is not
    guessed.
21. Rembrandt's two Met display-name records are merged under
    `artist_rembrandt`; do not reintroduce `artist_rembrandt_rembrandt_van_rijn`.

## Tests

```powershell
$env:PYTHONPATH = "data/scripts"
data/.venv/Scripts/python.exe -m unittest discover -s data/tests -v
```

The suite covers schema mapping, period/date consistency, required fields,
rights fields, controlled vocabularies, CSV/JSON consistency, unique IDs, artist
references, sample size, importer dry-run behavior, emulator safeguards,
reference/role validation, timestamps, batching, idempotency, and post-import
verification.

## Reproducibility

- Candidate selection is deterministic: CSV order and a fixed round-robin
  grouping.
- Object JSON and images are cached under `data/raw/` after the first run.
- The same input and mapping produce the same accepted IDs.
- The validation report records every rejection reason.
- The curated CSV/JSON files are the reviewable outputs; raw files are not
  committed.

## Rebuilding or expanding

The current dataset is 120 works. To rebuild it or expand beyond it:

1. Add more reviewed artists to `data/curated/artist_movements.csv`.
2. Increase the candidate selection limit:
   ```powershell
   data/.venv/Scripts/python.exe data/scripts/select_met_sample.py --limit 600 --max-per-artist 12
   ```
3. Build with explicit type targets:
   ```powershell
   data/.venv/Scripts/python.exe data/scripts/build_sample.py `
     --limit 120 --minimum 120 --max-per-artist 5 `
     --target "painting=45,photography=20,sculpture=15,printmaking=20,drawing=20"
   ```
4. Run `validate_dataset.py --check-images --min-count 120 --max-count 120 --expected-artists 29 --require-source-role`.
5. Run `report_sample.py` and review the summary.
6. Inspect a manual sample of the records.
7. Only then prepare the Firebase import.

Do not lower the validation rules just to reach 120. If a category is sparse,
document the gap rather than fabricating metadata. Public-domain coverage is
expected to be thin for Cubism, Surrealism, Contemporary Art, and Digital Art;
the sample should prove the pipeline before those gaps are addressed.

## Current limitations

- No catalog data has been imported into Firestore yet.
- Production import is intentionally not implemented or authorized.
- The Emulator import has not been executed in this phase.
- The importer requires the optional `firebase-admin` dependency.
- Digital Art and Contemporary Art may be absent from a public-domain sample.
- Color tags are automated visual heuristics, not curatorial facts.
- Descriptions are null because the Met API does not provide curatorial text.
