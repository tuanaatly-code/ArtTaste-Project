# Sample Dataset Summary

Generated: 2026-11-17T12:49:47+00:00

## Result

- Accepted artworks: **20**
- Artist documents: **14**
- Source: **Met Open Access CSV + Object API**
- Public-domain records: **20/20**
- Firebase writes: **none** (dry run only)

## Composition

- Types: drawing: 3, painting: 7, photography: 3, printmaking: 4, sculpture: 3
- Movements: baroque: 4, expressionism: 1, impressionism: 3, post_impressionism: 3, renaissance: 2, unknown: 7
- Periods: 19th_century: 13, baroque: 4, modern: 1, renaissance: 2
- Themes: architecture: 4, everyday_life: 1, landscape: 2, mythology: 2, nature: 5, portrait: 9

## Records

| ID | Title | Artist | Type | Movement | Period |
|---|---|---|---|---|---|
| `met_436617` | Portrait of a Bearded Man with a Ruff | Frans Hals | painting | baroque | baroque |
| `met_437680` | The Bridge at Villeneuve-la-Garenne | Alfred Sisley | painting | impressionism | 19th_century |
| `met_435871` | Gardanne | Paul Cézanne | painting | post_impressionism | 19th_century |
| `met_435644` | Madonna and Child | Giovanni Bellini | painting | renaissance | renaissance |
| `met_436618` | Anna van der Aar (born 1576/77, died after 1626) | Frans Hals | painting | baroque | baroque |
| `met_437682` | View of Marly-le-Roi from Coeur-Volant | Alfred Sisley | painting | impressionism | 19th_century |
| `met_435874` | The House with the Cracked Walls | Paul Cézanne | painting | post_impressionism | 19th_century |
| `met_263608` | Paul Poujaud, Mme. Arthur Fontaine, and Degas | Edgar Degas | photography | — | 19th_century |
| `met_260359` | [Ceylonese Group by a Tree] | Julia Margaret Cameron | photography | — | 19th_century |
| `met_284452` | Paule Gobillard, Jeannie Gobillard, Julie Manet, and Geneviève Mallarmé | Edgar Degas | photography | — | 19th_century |
| `met_191843` | Honoré de Balzac | Auguste Rodin | sculpture | — | 19th_century |
| `met_191850` | The Head of Mrs. Russell | Auguste Rodin | sculpture | — | 19th_century |
| `met_205721` | Napoléon III (1808–1873), Emperor of the French | Jean-Baptiste Carpeaux | sculpture | — | 19th_century |
| `met_334627` | St. Jerome Reading | Rembrandt (Rembrandt van Rijn) | printmaking | baroque | baroque |
| `met_360179` | The Riding School | Franz Marc | printmaking | expressionism | modern |
| `met_336387` | Landscape (Tree-trunks near a River) | Berthe Morisot | printmaking | impressionism | 19th_century |
| `met_333995` | Aristide Bruant, at His Cabaret | Henri de Toulouse-Lautrec | printmaking | post_impressionism | 19th_century |
| `met_335240` | Bacchanal | Nicolas Poussin | drawing | baroque | baroque |
| `met_337067` | Two Satyrs in a Landscape | Titian (Tiziano Vecellio) | drawing | renaissance | renaissance |
| `met_334224` | Scene in a Tavern at Civita Vecchia | Jean-Baptiste Carpeaux | drawing | — | 19th_century |

## Validation

- Candidates evaluated: 20
- Validation failures: 0
- Skipped for artist diversity: 5
- Image errors in independent check: 0

The independent validator checked:

1. CSV/JSON consistency
2. unique artwork IDs and Met object IDs
3. required fields and controlled vocabularies
4. public-domain status and CC0 license
5. Met HTTPS image URLs and image content types
6. artist references
7. sample size 15–20

## Missing or intentionally null data

- Descriptions: 20 null
- Unmapped movements: 7

Descriptions are null because the Met API does not provide curatorial
text for these records. No description was invented.

## Coverage limitations

- No Cubism, Surrealism, Abstract Art, Contemporary Art, or Digital Art
  records were accepted. Public-domain Met records for the selected
  artists were not available with the required metadata and images.
- Photography and sculpture carry null movement because the controlled
  movement vocabulary is painting-centric; an artist-level label would
  overstate the metadata.
- Color tags are deterministic visual heuristics, not curatorial facts.

## Firebase readiness

- `artworks_sample.json` and `artists_sample.json` are the import payloads.
- `seed_firestore.py` validates them and supports a dry run.
- The Firebase Emulator Suite is not started and no Firestore writes were made.
- The Android emulator is a separate tool and is not involved in this import.

## Expansion

To expand to 120 works, add reviewed artists to
`data/curated/artist_movements.csv`, increase the candidate limit, run
`build_sample.py --limit 120 --minimum 120` with explicit type targets,
and re-run the validator. Do not relax the validation rules to reach
the count.
