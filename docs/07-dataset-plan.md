# Dataset Plan — 120 Validated Artworks

## 1. Goal

Build an initial catalog of **120 genuine artworks** with trustworthy metadata, valid image URLs, and clear source attribution. Data quality is more important than volume.

Do not invent:

- titles,
- artist names,
- creation dates,
- movements,
- historical periods,
- descriptions,
- image URLs,
- rights information.

If a value cannot be verified, leave it `null` or omit the artwork from the validated set.

## 2. Primary source

The Metropolitan Museum of Art Open Access collection is the primary source because:

- it provides real object metadata,
- it marks public-domain objects,
- it provides image URLs,
- its object API is reachable from this environment.

Use the Open Access CSV for bulk candidate selection and the object API for validation.

- Open Access data: <https://github.com/metmuseum/openaccess>
- API documentation: <https://metmuseum.github.io/>
- Object endpoint: `https://collectionapi.metmuseum.org/public/collection/v1/objects/{objectID}`

The old `/public/collection/v1/search` endpoint was retired on 1 October 2026. If search is needed, use `/public/collection/v1.1/search`.

The Art Institute of Chicago API is a possible secondary source, but it returned HTTP 403 through the available fetch path on 16 November 2026. Verify access from the local network before depending on it.

## 3. Selection rules

Include an artwork only when:

- `isPublicDomain == true`,
- `primaryImageSmall` or `primaryImage` is a non-empty HTTPS URL,
- the image URL responds successfully and returns an image content type,
- the title and artist are present,
- the classification maps to one of the supported artwork types,
- the source object URL is present,
- the credit line or license can be recorded.

Exclude:

- books, library records, and archival documents,
- objects with no image,
- rights-restricted images unless explicit permission is documented,
- duplicate objects,
- objects whose metadata is too incomplete to support the app.

## 4. Mapping to the application schema

### Artwork type

Map Met `classification` values to the controlled vocabulary:

| Met classification | App type |
|---|---|
| Paintings | `painting` |
| Photographs | `photography` |
| Sculpture | `sculpture` |
| Drawings and Prints | `drawing` or `printmaking` |
| Prints | `printmaking` |
| Drawings | `drawing` |

Digital art will be rare in public-domain museum data. If a reliable, rights-cleared digital work cannot be found, leave the category sparse and document the limitation rather than mislabeling a work.

### Art movement

The Met API does not provide a reliable movement field. Use a **curated artist-to-movement table** reviewed by a human. For example:

- Vincent van Gogh → Post-Impressionism
- Claude Monet → Impressionism
- Rembrandt → Baroque
- Pablo Picasso → Cubism (only if the image rights allow use)

Do not infer movement from a keyword in the title alone. If the movement is uncertain, use `null`.

### Historical period

Derive from `objectBeginDate` only when the date is known:

| Date range | Period |
|---|---|
| 1400–1599 | Renaissance |
| 1600–1749 | Baroque |
| 1800–1899 | 19th Century |
| 1900–1945 | Modern |
| 1946–present | Contemporary |

These are broad application categories, not art-historical absolutes. If the object date is unknown or outside the ranges, use `null`.

### Themes

Map Met tags and object metadata to the controlled vocabulary:

- Nature: landscapes, plants, animals, gardens, seasons
- Portrait: portraits, self-portraits, figures
- Architecture: buildings, interiors, city views
- Landscape: explicit landscape tags
- Abstract: abstraction, non-figurative works
- Mythology: mythological subjects, classical gods
- Everyday Life: genre scenes, domestic life, markets, labor

A single artwork may have several themes. Unknown is allowed.

### Colors

Color tags are visual attributes, not historical facts. Generate candidate tags from the image with a deterministic script, then spot-check:

- `warm`: dominant reds, oranges, yellows
- `cool`: dominant blues, greens, violets
- `pastel`: high lightness, low saturation
- `dark`: low average luminance
- `neutral`: low saturation, browns/greys/beiges

Store at least one tag when the image is available. Document the algorithm and thresholds.

### Description

The Met API often does not provide a curatorial description. Do not fabricate one. Use a short factual fallback assembled only from verified fields:

> Oil on canvas, 1889. The Metropolitan Museum of Art.

If a museum description is available and rights allow it, store a short excerpt with attribution.

## 5. Curation workflow

1. Download the Met Open Access CSV.
2. Filter public-domain objects with images and supported classifications.
3. Sample across movements, types, periods, and themes.
4. Fetch full object JSON for candidates.
5. Validate image URLs and content types.
6. Apply the curated artist-to-movement map.
7. Derive period and basic themes.
8. Run color analysis and spot-check.
9. Produce `data/curated/artworks.csv` and `data/curated/artists.csv`.
10. Run a validation script that checks required fields, enum values, duplicate IDs, and URL health.
11. Review a sample manually before seeding Firestore.
12. Seed the emulator first, then the development Firebase project.

## 6. Validation report

The seed pipeline must produce a report containing:

- total candidate rows,
- accepted artworks,
- rejected reasons,
- missing optional metadata counts,
- duplicate IDs,
- invalid image URLs,
- license/rights counts,
- movement/type/period distribution.

The app must not be seeded with rows that fail required-field validation.

## 7. Rights policy

- Prefer public-domain/CC0 images.
- Record `sourceMuseum`, `sourceUrl`, `creditLine`, `license`, and `isPublicDomain`.
- Do not use a rights-restricted image merely because it is technically reachable.
- For the sponsored-content demo, use clearly labeled sample entries and do not imply a real artist paid for placement.

## 8. Known coverage risk

Public-domain collections are strong in Renaissance, Baroque, Impressionism, Post-Impressionism, Expressionism, and Abstract Art. They are weaker in Cubism, Surrealism, Contemporary Art, and Digital Art because many works are still under copyright.

This is a documented limitation, not a reason to fabricate metadata. The recommendation engine must handle sparse categories gracefully and show a useful fallback when a user selects a category with few works.
