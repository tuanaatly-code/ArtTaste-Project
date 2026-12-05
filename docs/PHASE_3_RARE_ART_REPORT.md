# ArtTaste Phase 3 — Rare Art / Hidden Gems

**Date:** 3 December 2026  
**Status:** Implemented, tested, and locally buildable  
**Scope:** Client-side Hidden Gems discovery section; no backend, schema, or deployment changes

---

## 1. Summary

Hidden Gems is a new Discover section that surfaces works which are:

1. meaningfully connected to the user's saved preferences, and
2. underrepresented in the ArtTaste catalog by an explicit, measurable criterion.

The section is computed entirely on the client from the existing catalog, preferences, recommendation response, and interaction exclusions. It does not call a new API, change recommendation scoring, or require a schema migration.

The section is inserted after For You:

```text
For You
Hidden Gems
New to ArtTaste
Beyond the Familiar
Explore a Feeling
```

The selection computation runs after the existing discovery sections are built, so it cannot consume the only candidates needed by New to ArtTaste, Beyond the Familiar, or Explore a Feeling. The finished section is then inserted after For You.

---

## 2. Files Changed

- [discovery_feed.dart](arttaste/app/lib/features/recommendations/domain/discovery_feed.dart)
- [recommendation_feed_screen.dart](arttaste/app/lib/features/recommendations/presentation/recommendation_feed_screen.dart)
- [hidden_gems_test.dart](arttaste/app/test/features/recommendations/hidden_gems_test.dart)
- [recommendation_feed_test.dart](arttaste/app/test/features/recommendations/recommendation_feed_test.dart)
- [PHASE_3_RARE_ART_REPORT.md](arttaste/docs/PHASE_3_RARE_ART_REPORT.md)

No backend, Firestore rules, Render configuration, R2 resource, or dependency was changed.

---

## 3. Selection Logic

### 3.1 Candidate relevance

An artwork is considered only if it has at least one explicit metadata connection to the user's saved preferences:

- selected movement equals `artMovement`;
- selected artwork type equals `artworkType`;
- any selected color occurs in `colors`;
- any selected theme occurs in `themes`;
- selected period equals `historicalPeriod`.

A work is never selected solely because it has missing metadata or is unfamiliar.

Relevance weighting:

```text
movement match:  3
theme match:     3
color match:     1
medium match:    1
period match:    1
```

The relevance value is used for ordering; it is not shown as a score or percentage.

### 3.2 Catalog rarity

The selector computes frequency maps from the current catalog:

```text
artistCounts[artistId]
movementCounts[artMovement]
```

A candidate must also meet at least one measurable rarity criterion:

- its artist occurs **at most 2 times** in the current catalog;
- its movement occurs **at most 2 times** in the current catalog;
- or it comes from an independent/non-Met source.

This is deliberately **catalog-relative**. The UI does not claim that a work is globally rare or that a percentage of users discovered it.

### 3.3 Labels

The displayed explanation uses one of:

- **Underrepresented Artist** — artist has at most 2 catalog works;
- **Rare in Our Collection** — movement has at most 2 catalog works;
- **Unexpected Discovery** — independent/non-Met source without the above frequency condition.

Example explanation:

```text
Underrepresented Artist · theme: nature, color: warm, medium: painting
```

All labels are derived from actual metadata/frequency, not invented popularity statistics.

### 3.4 Deduplication and exclusions

Hidden Gems excludes:

- artworks already used by For You;
- artworks already used by New to ArtTaste;
- artworks already used by Beyond the Familiar;
- artworks already used by Explore a Feeling;
- disliked or locally hidden artworks.

The builder uses the existing `used` set and `dislikedIds`/`hiddenIds`.

### 3.5 Diversity

Selection applies:

- maximum **1 work per artist**;
- maximum **2 works per movement**;
- maximum **2 works from the same source museum**;
- maximum **6 items** in the section.

These caps prevent a single artist or movement from dominating the section. The implementation is deterministic and uses the existing title/ID tie-breaker.

### 3.6 Ordering

Candidates are sorted by:

1. relevance descending;
2. rarity descending;
3. title;
4. artwork ID.

The section is computed **after** New to ArtTaste, Beyond the Familiar, and Explore a Feeling have been built. That preserves those existing sections, then inserts Hidden Gems after For You for presentation.

This is intentionally simple and explainable. It does not alter For You API scoring or ranking.

---

## 4. UI Changes

- Section title: **HIDDEN GEMS**.
- Subtitle: “Underrepresented works in our catalog, connected to your taste.”
- Small `auto_awesome` icon and a restrained left accent bar distinguish it from For You.
- Uses the existing `_DiscoveryCard` layout and `ArtworkImage`, preserving:
  - aspect ratio with `BoxFit.contain`;
  - Phase 2 `memCacheWidth` decoding;
  - like, dislike, save, and detail interactions.
- Empty state:
  - “No hidden gems yet. Add a few preferences or explore the other sections.”
- The main feed is not blocked while the section is computed. All data is already loaded.
- No separate loading request or backend call is added.

---

## 5. Performance Considerations

### Client-side only

The section reuses:

- the already-loaded `artworkCatalogProvider`;
- the existing recommendation response;
- existing preference/dislike state.

No new Firestore read or API call is introduced.

### Feed memoization

The feed screen now caches the built `DiscoveryFeed` keyed by:

- catalog list identity;
- recommendation list identity;
- preference values;
- disliked IDs;
- locally hidden IDs.

A page-reveal `setState` no longer rebuilds the entire discovery feed when the inputs are unchanged. The cache is invalidated when any relevant input changes.

This is a small, local change. It does not alter recommendation behavior or pagination state.

### Image decoding

Hidden Gems uses the existing `_DiscoveryCard` and `ArtworkImage` with the Phase 2 `memCacheWidth`, so it inherits:

- bounded decoded feed-image width;
- original URL/disk-cache behavior;
- aspect-ratio preservation.

### Complexity

The selector is O(catalog) for frequency maps and candidate evaluation, with a small sort and at most 6 selected items. It runs only when the memoized feed inputs change.

No device benchmark was available in this phase; the Phase 1 scoring benchmark and Phase 2 image/caching tests remain the relevant performance evidence.

---

## 6. Tests Added

### `hidden_gems_test.dart`

- Relevance: only works sharing explicit preferences are eligible.
- For You duplicate exclusion: hidden Gems never contains a For You artwork.
- Irrelevant artwork exclusion.
- Disliked artwork exclusion.
- Artist/movement diversity and deduplication.
- One work per artist cap.
- Empty state when no meaningful candidates exist.
- Empty catalog behavior.
- Incomplete-metadata artwork is not selected when it has no rarity criterion.
- Deterministic duplicate protection.

### `recommendation_feed_test.dart`

- Hidden Gems renders its empty state without suitable works.
- Existing feed, sponsored, New to ArtTaste outline, interaction, Saved/Liked, and collection tests remain.

---

## 7. Test Results

```text
Flutter tests:       147 passed
Backend tests:        67 passed
Data tests:          135 passed
Firestore rules:      43 passed
flutter analyze:     No issues found
Debug APK build:     SUCCESS
```

The Flutter count increased from 140 to 147: six Hidden Gems domain tests and one Hidden Gems UI empty-state test.

The debug APK was built with the existing local Emulator configuration:

```text
USE_FIREBASE_EMULATOR=true
FIREBASE_EMULATOR_HOST=127.0.0.1
API_BASE_URL=http://127.0.0.1:8000
```

No remote release APK or deployment was attempted.

Physical-device verification was **not** performed in this phase. The phone was reported as ADB `unauthorized`, and the local Emulators were not running during final verification. No device claim is made.

---

## 8. Known Limitations

1. **Catalog-relative only** — “rare” means underrepresented in this 132-work catalog, not globally rare. Labels reflect this.
2. **No view-history tracking** — the app does not currently store a “seen” set, so Hidden Gems cannot exclude every previously viewed artwork. It excludes For You, other sections, dislikes, and locally hidden works.
3. **Liked/saved history** is not passed into the feed builder; the section does not exclude liked/saved works to avoid adding two extra Firestore queries and feed dependencies.
4. **Selection is computed after existing sections**; on a very small catalog, Hidden Gems may be empty more often. The empty state handles this.
5. **No achievements or discovery percentages** were added. Those require real persisted discovery data and were intentionally excluded.
6. **No physical verification** of the new section in this phase.
7. The feature remains client-side and works from the existing catalog; it will not create rare content if the catalog has no underrepresented, relevant candidates.

---

## 9. Regression Review

- For You scoring, ranking, and sponsored-first placement are unchanged.
- New to ArtTaste, Beyond the Familiar, and Explore a Feeling are still constructed before Hidden Gems selection, preserving their eligibility.
- Existing like, dislike, save, and detail navigation are reused.
- Phase 2 image decode hints and backend caching are untouched.
- Phase 2 backend catalog cache, dislike query, and timeout configuration remain.
- No schema migration or production data change.
- No Render configuration or deployment change.
- Local demo scripts and configuration remain intact.

---

## 10. Final Assessment

Hidden Gems is a stable, deterministic, client-side feature that adds a meaningful discovery section without changing the recommendation API or database. Its rarity claims are honest and catalog-relative, its diversity caps prevent domination by one artist/movement, and the empty state handles insufficient candidates.

It is ready for local demonstration and further visual review. Public/production deployment remains blocked by the Phase 2 external prerequisites and is outside this phase.
