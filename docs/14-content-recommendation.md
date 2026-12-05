# Content Recommendation Engine

Phase 5.2 implements the deterministic, explainable content-based scorer used
before interaction-based personalization is added.

## Inputs

User preference dimensions:

| User field | Artwork field | Type |
|---|---|---|
| `movements` | `artMovement` | scalar string or null |
| `artworkTypes` | `artworkType` | scalar string |
| `colors` | `colors` | string array |
| `themes` | `themes` | string array |
| `periods` | `historicalPeriod` | scalar string or null |
| `excludedTypes` | `artworkType` | hard exclusion |

The backend uses the canonical Firestore vocabulary. Unknown values are rejected
by Pydantic validation.

## Scoring formula

For each artwork and each preference category `c`:

```text
match(c) = 1.0 if a scalar preference exactly matches the artwork value, else 0.0
match(c) = |selected ∩ artwork| / |selected| for colors and themes
```

For colors and themes, this measures how much of the user's selected set is
present. It does not penalize an artwork for having additional valid tags.

The weighted score is:

```text
score = Σ(weight(c) × match(c)) / Σ(weight(c))
```

The denominator includes only **active** categories:

- the user selected at least one value in the category, and
- the artwork has metadata for that category.

Therefore:

- empty preference categories are omitted,
- null or missing artwork metadata is omitted for that artwork,
- missing metadata never adds a fabricated match,
- missing metadata does not create a zero penalty from an otherwise unavailable
  category,
- a category whose metadata is present but does not match contributes zero,
  because the comparison was possible.

Scores are in `[0, 1]`.

## Initial weights

| Category | Weight |
|---|---:|
| Movements | 0.32 |
| Artwork types | 0.25 |
| Colors | 0.18 |
| Themes | 0.15 |
| Periods | 0.10 |

Weights are configurable through `ScoringWeights`. They need not sum to 1.0
because active-category normalization handles the denominator. Negative weights
and all-zero weights are rejected.

## Exclusions and candidate handling

1. Excluded artwork types are removed before scoring and fallback.
2. Duplicate `artworkId` values are removed, keeping the first occurrence.
3. An excluded artwork can never appear in fallback results.
4. If no candidates remain, the response contains an empty list and
   `fallbackUsed: false`.

## Diversity and deterministic ordering

Positive candidates are ordered by:

```text
score descending,
artistId ascending,
title ascending,
artworkId ascending
```

The selector limits each artist to at most two works while alternatives exist.
If the remaining eligible artists cannot fill the requested limit, deferred
works may fill the rest. This keeps the default result from being dominated by a
single prolific artist such as Rembrandt.

All ordering is deterministic. There is no random shuffle and no popularity
signal in this phase.

## Cold start and fallback

### No preferences selected

The engine returns a deterministic diverse discovery list. Items have score
`0.0`, no matched categories, and an explanation that explicitly says no
preferences were selected. It does not claim a metadata match.

### Preferences selected, but no positive matches

The engine returns a diverse discovery fallback with score `0.0`. Explanations
state that no selected preference metadata matched. They never name a category
or value that did not actually match.

### Very small candidate set

If fewer positive candidates exist than the requested limit, remaining
non-matching works may fill the page as explicit fallback items. All excluded
types remain excluded.

### One or many preference dimensions

One-category users are scored using only that category's active weight. Users
with many categories are scored across all available categories. Every case uses
the same normalization and fallback rules.

## Response structure

`POST /v1/recommendations/preview` returns:

```json
{
  "items": [
    {
      "artworkId": "met_436535",
      "score": 0.82,
      "matchedCategories": ["movements", "colors", "themes"],
      "explanation": "Matches movement: post_impressionism; color: warm; theme: nature",
      "fallback": false
    }
  ],
  "candidateCount": 120,
  "excludedCount": 0,
  "fallbackUsed": false,
  "generatedAt": "2026-11-18T14:00:00Z"
}
```

Explanations are generated from the actual intersection between preference and
artwork metadata. A matched category is listed only when at least one value
matched.

## Phase boundary

- Phase 5.2 added the stateless preview; Phase 5.3 wires the authenticated
  `/v1/recommendations` endpoint.
- The preview route is development-only, disabled by default, and enabled only
  with `ARTTASTE_ENABLE_PREVIEW=true`. Production configuration rejects that
  setting.
- The authenticated endpoint verifies a Firebase ID token, reads
  `users/{uid}` preferences, reads the Firestore artwork catalog, and filters
  `users/{uid}/interactions` with `reaction == "dislike"` before scoring.
- Missing profiles use cold-start preferences. Missing backend Firebase
  configuration or catalog access fails closed.
- A malformed artwork document is logged with its document ID and validation
  failure and returns a controlled generic `503`; it is never silently skipped
  and never exposes Pydantic details to the client.
- Local Emulator mode is explicit, development/test-only, uses the
  `demo-arttaste` project, loopback Auth/Firestore hosts, and anonymous
  credentials. Production aliases reject it.
- Flutter's Emulator flag initializes its own `demo-arttaste` Firebase options;
  the production Firebase project is not used in that mode.

- Likes, dislikes, and saves are stored as owner-scoped interaction state; they
  are filtering signals now, not an interaction-based ranking model. No
  interaction affinity or learning-to-rank model is part of Phase 5.3.
- Sponsored works and My Art Taste remain future work.

## Phase 5.4 discovery evolution (design only)

**Status: not implemented. The current content-based scorer and weights remain
the production path for the 7 December deadline.**

The product goal is discovery, not maximum similarity. Personalization should
shape a starting point while still introducing unfamiliar artists, styles, and
works. The planned architecture has two distinct stages.

### Candidate generation

Generate a broad, deduplicated candidate set from:

- similar artworks;
- other works by liked or saved artists;
- artists connected through style, theme, color, movement, or visual
  characteristics;
- recently added artworks;
- emerging artist collections;
- unfamiliar works that are still meaningfully related to the user's taste.

Exclusions and dislikes must be applied before ranking. Stable artwork IDs must
be deduplicated.

### Ranking signals

Evaluate candidates using separate, documented signals:

| Signal | Purpose |
|---|---|
| Taste similarity | Relevance to the current profile and feedback |
| Artist diversity | Prevent one artist or movement from dominating |
| Novelty | Avoid showing only already-known artists/styles |
| Exploration potential | Create meaningful stretch beyond the familiar |
| User feedback | Refine ranking from likes, dislikes, and saves |
| Metadata confidence | Avoid overconfident ranking from incomplete metadata |
| Recency | Surface new or newly verified works where appropriate |

No new weights are proposed here. Ranking changes require offline evaluation,
deterministic tests, and review before changing production behavior. The goal
is not to maximize similarity alone and must not recommend only artists and
styles the user already knows.

### Feed mapping

- **For You** — current personalized scorer and explanations.
- **Beyond the Familiar** — future candidate source emphasizing taste-adjacent
  unfamiliar artists and movements.
- **Emerging Voices** — future curated/verified lesser-known artist collection.
- **Explore a Feeling** — future mood/theme-led discovery, using existing
  controlled themes/colors until taxonomy changes are approved.

Sections without real, relevant data must be omitted rather than populated with
fallback works presented as discovery.

## Discovery status labels (planned, no scoring effect)

The discovery feed may eventually display three independent, evidence-backed
labels on artwork cards:

| Label | Meaning | Required evidence discipline |
|---|---|---|
| **Recent work** | The artwork was produced within the configured recent-production period (initially 2000–2026) | Uses the artwork's production date; hidden when unknown |
| **Active artist** | Reliable evidence supports recent artistic activity by the artist | Recent works, exhibitions, official gallery profiles, or credible institutional sources; birth/living status alone is insufficient |
| **Emerging artist** | Reliable, traceable evidence supports an emerging career stage | Documented evidence; age, birth year, artwork date, or limited museum representation alone are insufficient |

Labels are independent and may co-occur. They must be visually secondary,
explain themselves on tap, and be hidden when evidence or verification is
insufficient. Unverified candidates must not be shown as confirmed facts.

The labels are explanatory metadata, not ranking signals. They must not
automatically alter recommendation scores, weights, or fallback behavior. They
may later support **Emerging Voices**, while the existing Familiarity,
Exploration, and Serendipity principles remain unchanged.

No final schema is introduced in this phase. Future metadata must minimally
carry status type, verification status, evidence/source URL, evidence basis, and
verification date where available. Only verified records may be published as
labels.

## Sparse Commons metadata

The Commons canonical pilot adapter deliberately leaves `colors`, `themes`, and
`artMovement` empty/null rather than inferring them from Commons categories.
The current scorer already handles empty preference categories and missing
artwork metadata through active-category normalization; no scoring or weight
changes are made for the pilot. These records must remain review-only until
their metadata is curated or a separate source-neutral validation policy is
approved.

The source-neutral importer validates these sparse records but will not write
them to Firestore until a non-Commons delivery `imageUrl` exists. The existing
Met import path and recommendation scoring are unchanged.
