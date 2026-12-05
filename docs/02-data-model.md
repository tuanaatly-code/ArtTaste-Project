# Firestore Data Model

This document is the contract between the Flutter app, the FastAPI service, and the seed scripts. Changes to field names or enum values must be made here first.

## 1. Conventions

- Firestore collections are top-level unless there is a strong reason otherwise.
- Document IDs are stable strings. Artwork IDs are prefixed by source: `met_436535`, `aic_129884`.
- Artist IDs are stable name-derived slugs (`artist_<slug>`); the original Met source artist ID is retained separately as `sourceArtistId`.
- Timestamps use Firestore `Timestamp` values written with `FieldValue.serverTimestamp()`.
- Enum values are lower_snake_case in code and Firestore. The UI may display human-readable labels.
- Nullable historical metadata stays `null` when unknown. Do not invent values.
- `createdAt` is immutable after creation.

## 2. Controlled vocabulary

The Firestore rules validate preference updates against these exact values.
Keep this section, `firebase/firestore.rules`, and
`data/scripts/met_schema.py` in sync when the taxonomy changes. The
`preferences.version` field exists to make taxonomy changes explicit.

### Art movements

```text
impressionism
post_impressionism
surrealism
cubism
expressionism
abstract_art
baroque
renaissance
contemporary_art
```

### Artwork types

```text
painting
photography
sculpture
digital_art
drawing
printmaking
```

### Colors

```text
warm
cool
pastel
dark
neutral
```

### Themes

```text
nature
portrait
architecture
landscape
abstract
mythology
everyday_life
```

### Historical periods

```text
renaissance
baroque
19th_century
modern
contemporary
```

### Interaction actions

```text
like
dislike
save
skip
```

## 3. Collections

### `users/{uid}`

Document ID: Firebase Authentication UID. The `uid` field must equal the
document ID.

```json
{
  "uid": "firebaseUid123",
  "email": "ada@example.com",
  "preferences": {
    "movements": [],
    "artworkTypes": [],
    "colors": [],
    "themes": [],
    "periods": [],
    "version": 1
  },
  "excludedTypes": [],
  "schemaVersion": 1,
  "onboardingCompleted": false,
  "createdAt": "<server timestamp>",
  "updatedAt": "<server timestamp>"
}
```

Notes:

- This is the registration profile. It is created only after a successful
  Firebase Authentication registration.
- `uid` must equal the document ID and `email` must equal the authenticated
  user's token email.
- `preferences` uses the exact agreed keys:
  `movements`, `artworkTypes`, `colors`, `themes`, `periods`, and `version`.
  All preference arrays are empty at creation and `version` is `1`.
- `excludedTypes` is empty at creation.
- `schemaVersion` is `1`.
- `onboardingCompleted` is `false` at creation. Profiles created before this
  field existed are treated as incomplete when the field is absent.
- Onboarding writes the selected preference arrays and `excludedTypes`, sets
  `onboardingCompleted` to `true`, and updates `updatedAt`.
- `createdAt` and `updatedAt` are server timestamps. Both are set at creation;
  `updatedAt` changes on later profile updates.
- `uid`, `email`, `schemaVersion`, and `createdAt` are immutable.
- Only `preferences`, `excludedTypes`, `onboardingCompleted`, and `updatedAt`
  may be updated by the client. `onboardingCompleted` can only transition from
  missing/false to true.
- `displayName` is not part of the profile schema.
- `preferences` stores explicit selections, not derived affinity scores.
- Sign-in must never create or overwrite a profile.

The client-side create rule is in
[`firebase/firestore.rules`](../firebase/firestore.rules). It is not deployed
until the rules review is approved.

### `artworks/{artworkId}`

Document ID: `artworkId`, using the existing stable source-prefixed ID, such as
`met_436617`. The `artworkId` field must equal the document ID.

```json
{
  "artworkId": "met_436617",
  "title": "Portrait of a Bearded Man with a Ruff",
  "artist": "Frans Hals",
  "artistId": "artist_frans_hals",
  "imageUrl": "https://images.metmuseum.org/CRDImages/ep/web-large/DP145927.jpg",
  "sourceImageUrl": null,
  "description": null,
  "creationDate": "1625",
  "artMovement": "baroque",
  "artworkType": "painting",
  "colors": ["dark", "neutral"],
  "themes": ["portrait"],
  "historicalPeriod": "baroque",
  "sourceMuseum": "The Metropolitan Museum of Art",
  "sourceUrl": "https://www.metmuseum.org/art/collection/search/436617",
  "isSponsored": false,
  "creditLine": "The Jules Bache Collection, 1949",
  "license": "CC0",
  "isPublicDomain": true,
  "sourceObjectId": "436617",
  "sourceArtistId": "161974",
  "sourceArtistRole": "Artist",
  "metadataSource": "Met Open Access CSV + Object API",
  "schemaVersion": 1,
  "createdAt": "<server timestamp>",
  "updatedAt": "<server timestamp>"
}
```

Required fields:

- `artworkId`, `title`, `artist`, `artistId`, `imageUrl`, `artworkType`,
  `colors`, `themes`, `sourceMuseum`, `sourceUrl`, `isSponsored`, `license`,
  `isPublicDomain`, `sourceObjectId`, `metadataSource`, `schemaVersion`,
  `createdAt`, and `updatedAt`.
- `sourceArtistId` and `sourceArtistRole` are required for the current Met
  dataset. If a future source genuinely has no artist constituent, the
  provenance fields may be null; that must be an explicit exception.
- `colors` and `themes` are string arrays. The current dataset has non-empty
  arrays for every artwork.
- `artMovement`, `historicalPeriod`, `description`, `creationDate`, and
  `creditLine` may be `null`. The current dataset has 45 null movements, 120
  null descriptions, 4 null creation dates, and no null historical periods or
  credit lines.
- `sourceImageUrl` is optional for legacy records whose `imageUrl` is the
  original Met image. After an image is migrated to R2, `imageUrl` becomes the
  R2 delivery URL and `sourceImageUrl` must retain the original Met image URL.
- Source-neutral image provenance may also include optional `sourceType`,
  `licenseUrl`, `attribution`, `sourceFileId`, `redistributionAllowed`,
  `commercialUseAllowed`, `shareAlike`, and `imageModified` fields.
  `sourceType` is `met_museum` or `wikimedia_commons`; legacy records may omit
  it. Commons records require an HTTPS Commons File page in `sourceUrl`, an
  `upload.wikimedia.org` `sourceImageUrl`, a source file ID, an explicit
  supported license and license URL, attribution, and redistribution/commercial
  permission fields. The 15-record Commons pilot manifest is image-migration
  input, not yet a complete canonical import.
- `schemaVersion` is `1`.
- `createdAt` is a server timestamp set only on initial creation and preserved
  on re-import.
- `updatedAt` is a server timestamp refreshed on import.

Provenance and identity rules:

- `artworkId` equals the document ID.
- `artistId` references the canonical artist document and is not regenerated
  from display names during import.
- `sourceObjectId` is the original Met object ID.
- `sourceArtistId` is the Met Object API `constituents[].constituentID`, not the
  raw CSV `Constituent ID`.
- `sourceArtistRole` preserves the exact Met role, such as `Artist`, `Maker`, or
  `Former Attribution`. `met_13008` must retain `Former Attribution` and must
  not be presented as an unqualified confirmed attribution.
- `artwork.artist` preserves the museum's display attribution label. It is not
  required to equal `artists/{artistId}.name`.
- `metadataSource`, `creditLine`, `license`, and `isPublicDomain` are retained for
  attribution and rights auditing.
- `imageUrl` is the delivery URL used by the app. Once migrated, it may point at
  an R2 public HTTPS object; `sourceImageUrl` must then retain the original Met
  image URL. Never replace the source URL, license, credit line, or attribution.
- For source-neutral records, `licenseUrl` and `attribution` are mandatory when
  required by the source license. CC BY-SA records also carry the share-alike
  obligation; `imageModified` records whether a derivative was made. The app
  must display attribution and license information where required.
- Commons pilot records may have empty `colors`/`themes` arrays and a null
  `artMovement`; do not infer these from Commons categories. `imageUrl` may be
  null before R2 migration. These records are a separate review-only pilot and
  are not part of the canonical Met dataset.
- Source-neutral import path: `data/scripts/import_catalog.py` validates
  `artworks`/`artists` reports, rejects missing delivery URLs for actual writes,
  skips existing IDs, and is Emulator-only when applying. The existing
  `seed_firestore.py` remains the Met-specific importer.
- R2 handoff: `data/scripts/merge_r2_patch.py` applies a migration patch to the
  complete Commons catalog by exact `artworkId`, updating only delivery and
  provenance fields. It rejects unknown/duplicate/incomplete entries and writes
  a separate merged catalog for `import_catalog.py`.

`isSponsored` is a display flag. The authoritative campaign status is
`sponsored_content.status`; the seed/validation script must keep both consistent.

### `artists/{artistId}`

Document ID: `artistId`, using the existing stable curated slug, such as
`artist_frans_hals`. The `artistId` field must equal the document ID.

```json
{
  "artistId": "artist_frans_hals",
  "name": "Frans Hals",
  "biography": "Dutch, Antwerp 1582/83–1666 Haarlem",
  "imageUrl": null,
  "website": null,
  "artistType": "individual",
  "sourceArtistId": "161974",
  "schemaVersion": 1,
  "createdAt": "<server timestamp>",
  "updatedAt": "<server timestamp>"
}
```

Required fields:

- `artistId`, `name`, `artistType`, `schemaVersion`, `createdAt`, and
  `updatedAt`.
- `biography`, `imageUrl`, `website`, and `sourceArtistId` are optional/nullable.
  The current dataset has a biography for every artist, and null image/website
  for every artist.

Rules:

- `artistId` equals the document ID and is not derived from source ID or
  display name during import.
- `sourceArtistId` is provenance and must be unique across canonical artist
  documents.
- `artistType` values: `individual`, `collective`, `unknown`.
- `createdAt` is immutable after initial creation; `updatedAt` refreshes on
  import.
- `artwork.artist` display labels may differ from `artists.name`; do not force
  string equality.

### Flutter catalog mapping

The read-only Flutter catalog integration lives under
[`app/lib/features/catalog`](../app/lib/features/catalog):

- `Artwork` and `Artist` domain models map the fields above.
- The Firestore document ID is used as the canonical `artworkId`/`artistId`,
  not the field value from the document body.
- Nullable fields (`description`, `creationDate`, `artMovement`,
  `historicalPeriod`, `creditLine`, artist biography/image/website) stay null
  when absent; the UI does not fill them with invented text.
- `colors` and `themes` are parsed as string lists. Numeric `schemaVersion`
  and boolean rights fields are parsed defensively.
- `FirestoreArtworkRepository` and `FirestoreArtistRepository` expose read-only
  streams. Clients do not write catalog documents.
- Malformed documents are skipped with a debug log; a missing individual
  document resolves to `null`.
- Riverpod providers expose catalog, individual artwork, and artist lookup
  states. `/artworks/:artworkId` renders the detail screen.
- The Home route renders the authenticated recommendation feed; `/saved` renders
  the owner's saved works.
- The detail screen resolves `artwork.artistId` against the artist catalog and
  falls back to the preserved museum attribution label only when the artist
  document is unavailable.
- Recommendation and interaction integrations are documented below.

### `users/{uid}/interactions/{artworkId}`

The canonical Phase 5.3 interaction document is owner-scoped and keyed by the
artwork ID:

```text
users/{uid}/interactions/{artworkId}
```

Example:

```json
{
  "artworkId": "met_436535",
  "reaction": "like",
  "saved": true,
  "createdAt": "<server timestamp>",
  "updatedAt": "<server timestamp>"
}
```

Fields:

- `artworkId`: must equal the interaction document ID and reference an existing
  `artworks/{artworkId}` document.
- `reaction`: `"like"`, `"dislike"`, or `null`. A single field makes like and
  dislike mutually exclusive.
- `saved`: boolean, independent of `reaction`.
- `createdAt`: server timestamp set on first create.
- `updatedAt`: server timestamp refreshed on every interaction update.

Rules:

- Only the authenticated owner may read or write the interaction.
- The document path and `artworkId` must match; the artwork must exist.
- Like and dislike are mutually exclusive because they share `reaction`.
- Save is independent: liking/disliking never changes `saved`, and unsaving
  never erases a reaction.
- Repeated writes use the same deterministic document ID and do not create
  duplicates.
- Unsave is an update with `saved: false`; interaction documents cannot be
  deleted by clients.
- Interaction writes cannot modify `users/{uid}` or `artworks/*`.
- The backend filters out artworks whose interaction has `reaction == "dislike"`
  before scoring.

The older top-level `interactions/{interactionId}` rules are retained for
compatibility with historical data, but new clients write the owner-scoped
subcollection above.

### `sponsored_content/{campaignId}`

```json
{
  "artworkId": "met_436535",
  "artistId": "artist_vincent_van_gogh",
  "status": "active",
  "targetTags": ["impressionism", "nature"],
  "createdAt": "<server timestamp>",
  "campaignName": "Demo campaign"
}
```

Rules:

- `status` values: `active`, `paused`.
- Only `active` campaigns are readable by clients.
- A sponsored artwork must still pass the user's type exclusions and relevance threshold.
- Sponsored cards are clearly labeled in the UI and are never counted as organic recommendations.
- The demonstration campaign must not imply that a real artist paid for placement unless that is true.

## 4. Security rules summary

| Collection | Read | Write |
|---|---|---|
| `users` | Own document only | Own document, restricted fields |
| `artworks` | Authenticated users | Admin SDK only |
| `artists` | Authenticated users | Admin SDK only |
| `users/{uid}/interactions/{artworkId}` | Owner only | Owner only, validated state |
| `sponsored_content` | Active campaigns only | Admin SDK only |

The full draft is in [`firebase/firestore.rules`](../firebase/firestore.rules). Rules must be tested with the emulator before deployment.

## 5. Queries and indexes

Expected client queries:

- Saved artworks: `interactions` where `userId == uid`, `action == "save"`, order by `timestamp` descending.
- Recent interactions: `interactions` where `userId == uid`, order by `timestamp` descending.
- Explore by movement: `artworks` where `artMovement == value`, order by `title`.
- Explore by type: `artworks` where `artworkType == value`, order by `title`.
- Explore by period: `artworks` where `historicalPeriod == value`, order by `title`.
- Active campaigns: `sponsored_content` where `status == "active"`.

The recommendation service loads the full catalog through the Admin SDK and filters in Python. It does not rely on Firestore `not-in` or complex array queries, which have limits and can produce brittle behavior.

## 6. Derived data

Derived taste profiles and recommendation scores are **not stored** in the MVP. They are computed by the recommendation service on demand. This avoids stale data and keeps the client from writing values it should not control. If performance later requires caching, the cache will be server-owned and versioned.

## 7. Migration policy

The `preferences.version` field allows a future migration if the onboarding taxonomy changes. Seed scripts must be idempotent: rerunning them should update existing documents by ID, not create duplicates.

## 8. Future source-independent ingestion model (design only)

**Status: not implemented.** The current `artworks` and `artists` schema,
collection paths, 120 records, and 29 artist records are unchanged. No new
collections or fields should be created until the ingestion design is approved.

### 8.1 Separation of concerns

| Layer | Responsibility |
|---|---|
| Source adapter | Fetch and normalize museum API, open-dataset, artist-submission, or curator-source records |
| Rights gate | Verify attribution, license, public-domain/submission permission, and image reuse before publication |
| Moderation | Track pending, verified, and rejected submissions; keep non-verified records out of the public catalog |
| Canonical publication | Write approved records to `artworks`/`artists` with stable IDs and approved provenance |

Proposed internal collections, not yet created:

```text
ingestion_sources/{sourceId}
ingestion_submissions/{submissionId}
ingestion_runs/{runId}
```

Do not expose pending or rejected submissions through the public catalog,
Explore, or recommendation endpoints.

### 8.2 Field placement decisions

| Field | Canonical artwork? | Decision |
|---|---|---|
| `sourceType` | Proposed, pending approval | Useful for provenance and presentation; add only in an approved schema migration |
| `sourceUrl` | Yes | Already present; preserve source attribution |
| `license` | Yes | Already present; publication requires an explicit reusable license |
| `verificationStatus` | Primarily moderation layer | Pending/rejected belong in moderation; a published record may expose a verified status only after approval |
| `artistType` | Artist record | Already present; do not duplicate per artwork |
| `tags` | Ingestion/moderation until taxonomy review | Do not add generic tags blindly; current `colors`, `themes`, and movement/type fields are controlled vocabulary |
| `artistId` | Canonical artwork/artist relationship | Already present; preserve stable artist references |

### 8.3 Invariants

- Existing artwork IDs such as `met_436617` and artist IDs such as
  `artist_frans_hals` remain stable.
- Every published artwork has a traceable source URL, attribution, and license.
- Artist-submitted images are not assumed freely reusable.
- No fabricated artists, artworks, provenance, or license values.
- Recommendation code consumes normalized canonical records, not
  source-specific payloads.
- A source adapter failure is isolated from existing catalog data.
- Ingestion is idempotent by stable source/object identity; reruns do not create
  duplicate canonical documents.
