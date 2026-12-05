# ArtTaste Phase 7 — Feed Personalization, Profile Themes & UX

**Date:** 3 December 2026  
**Scope:** Feed personalization, profile palette corrections, scroll-to-top, profile-photo feasibility  
**Deployment:** Not attempted

---

## 1. Executive Summary

- Traced preferences from Firestore through the FastAPI endpoint and into every Flutter feed section.
- Fixed two separate causes of the catalog-like feed:
  1. Catalog-based sections ignored excluded types and had no item limits.
  2. The scorer had no artwork-type priority and no liked-artwork signal.
- Added bounded sections and excluded-type filtering to all feed sections.
- Corrected profile backgrounds and decorative accents so all five templates visibly respond to all five palettes.
- Made the `ARTTASTE` header pinned and tappable to return the feed to the top.
- Profile photo upload was **not implemented** because no safe, free upload path exists in the current project. The exact blockers and safe options are documented below.
- All demo state was restored; the existing safe test account was not deleted.

---

## 2. Feed Personalization — Root Cause

The problem was not one bug. There were four separate causes.

### 2.1 Excluded types were filtered only in For You

The FastAPI endpoint correctly reads the profile's `excludedTypes` and removes those artworks from recommendation candidates.

However, `buildDiscoveryFeed` did not receive `excludedTypes` at all. It used the full Firestore catalog for:

- New to ArtTaste
- Beyond the Familiar
- Explore a Feeling
- Hidden Gems

So sculpture was excluded from For You but reappeared through catalog-based sections.

### 2.2 Catalog sections were unbounded

`buildDiscoveryFeed` appended:

- every independent-source artwork to New to ArtTaste;
- all matching works to Beyond the Familiar;
- all matching works to Explore a Feeling;
- up to six Hidden Gems.

Only Hidden Gems had a cap. Pagination then revealed every remaining item in those sections, so the feed could expose almost the entire 132-work catalog.

The end-of-collection state was reachable only after a very long scroll.

### 2.3 Selected artwork type had no priority

The scorer's artwork-type weight was 0.25. The other categories were weighted together, so a non-painting whose movement/theme/color/period matched could score above a painting that matched only the selected type.

Selecting Painting did not mean “avoid all other media,” but it should have made paintings the strongest priority. Before this phase it did not reliably do so.

### 2.4 Liked works were not part of personalization

The backend interaction repository exposed only disliked IDs. The recommendation endpoint never read liked artwork IDs, and the scorer had no liked-work signal.

A liked painting therefore could not deliberately influence ranking. At the same time, the client sections could make unrelated catalog media look as if the like had caused them.

### 2.5 Preference storage/editor/API were not the root cause

The following were inspected and found to work correctly:

- `users/{uid}.preferences`
- Preferences editor save
- Profile → API boundary
- Empty preference fields meaning “no selection”
- Dislike filtering
- New-user fallback

The failure was in ranking priority and feed construction, not in preference persistence.

---

## 3. Recommendation and Feed Changes

### Backend

- `InteractionRepository` now reads liked artwork IDs as well as disliked IDs.
- The authenticated endpoint passes liked IDs to the scorer.
- `ScoredCandidate` now records:
  - whether the artwork's type is explicitly selected;
  - liked similarity.
- Ranking now orders selected artwork types ahead of other media when explicit preferences are active.
- Liked similarity is a small secondary boost only:
  - same artwork type is required;
  - at least one shared theme or movement is required;
  - the candidate must already have a positive explicit-preference score;
  - the maximum boost is 0.06.
- Cross-media likeness is deliberately rejected, so liking a painting portrait cannot boost photography or printmaking portraits.
- Excluded types remain removed before scoring.
- Empty preference categories still mean “not selected,” not “negative.”

### Flutter

- `buildDiscoveryFeed` now accepts `excludedTypes` and filters the catalog before building any section.
- Excluded types are also checked again in For You to guard against stale recommendation responses.
- Caps added:
  - For You: 12
  - New to ArtTaste: 6
  - Beyond the Familiar: 6
  - Explore a Feeling: 6
  - Hidden Gems: 6
- Maximum feed size is now **36 items**, down from the previous catalog-scale feed.
- Duplicate prevention remains via the shared `used` set.
- Existing sections were preserved; none were deleted.
- Pagination and end-of-feed behavior remain intact.

No ML dependency or new recommendation algorithm was introduced.

---

## 4. Before / After

### Before

- For You returned up to 20 items.
- New to ArtTaste could include every independent work.
- Beyond/Feeling used the full catalog without caps.
- Sculpture was removed from For You but could reappear in catalog sections.
- The demo feed could approach the full 132-work catalog.
- Liked works had zero effect on ranking.

### After — demo account

Authenticated request result:

```text
items:          20
fallbackUsed:  false
excludedCount: 17
types:         all painting
```

The first recommendations were painting landscapes/nature matches. Later portraits received a smaller “similar to a work you liked” secondary boost. No sculpture appeared.

Feed upper bound:

```text
For You            12
Hidden Gems         6
New to ArtTaste     6
Beyond Familiar     6
Explore a Feeling   6
----------------------
Maximum            36
```

Physical checks:

- The feed reached “You've reached the end of the collection.” after the bounded set.
- No sculpture was observed in the feed.
- A temporary Photography preference produced visible Photography cards in the next feed.
- Baseline preferences were restored afterward.
- The header remained fixed while scrolling and returned to the top when tapped.

---

## 5. Profile Palette — Root Cause and Fixes

### Root cause

`_profileBackground` accepted only `templateId`, not the accent. Every template therefore had one fixed page background:

- Minimal Gallery: shared paper background
- Art Journal: fixed cream
- Vintage Museum: fixed parchment
- Colorful Scrapbook: fixed blush
- Modern Curator: fixed warm gray

Accent colors were used mainly for small labels, icons, or buttons. In Minimal Gallery and Modern Curator the visible surface stayed largely unchanged across palettes. Modern's dark header was also fixed ink, with only a small accent label.

### Fixes

- `profileBackgroundColor(templateId, accentId)` now blends every template's base paper with its selected accent.
- Minimal Gallery:
  - icon container now has an accent-tinted background and accent border;
  - page background responds to the palette.
- Art Journal:
  - accent left rule;
  - tinted page background.
- Vintage Museum:
  - tinted page background plus existing accent monogram, rules, and frame borders.
- Colorful Scrapbook:
  - tinted page background plus its existing accent header and blocks.
- Modern Curator:
  - accent band inside the dark header;
  - accent label;
  - tinted page background;
  - header remains dark ink to preserve the template identity.

The contrast helpers from Phase 6.2 remain in use.

### Automated palette tests

- All 25 template/accent combinations render at 320 px without overflow.
- Every template produces five distinct background values.
- All accent foregrounds pass the existing contrast test:
  - text on light ≥ 4.5
  - text on dark ≥ 3.0
  - text on filled accent surface ≥ 4.5

### Physical palette checks

Captured and inspected:

- Minimal Gallery: Warm vs Dark
- Art Journal: Cool
- Vintage Museum: Pastel
- Colorful Scrapbook: Neutral
- Modern Curator: Warm vs Dark

Each showed a visibly different page, header/panel, rule, border, or band. All text remained readable. Modern Dark changed the band/label to light paper and the page to a gray tint; Modern Warm showed a red/brown band and warm page.

Demo profile restored to **Minimal Gallery / Warm**, its state at the start of this phase.

---

## 6. Scroll-to-Top

Implementation:

- The header is now outside the scrollable list and remains pinned.
- The `ARTTASTE` title is an `InkWell` with:
  - a small up-chevron;
  - `Tooltip('Back to top')`;
  - `Semantics(button: true, label: 'Back to top')`.
- Tapping calls the existing `ScrollController.animateTo(0)`.
- No duplicate controller was introduced.
- After returning from artwork detail, the same controller is still used.
- Scrolling, pagination, and pull-to-refresh are otherwise unchanged.

Physical verification:

- Scrolled deep into the feed.
- Header stayed visible.
- Tapped `ARTTASTE`.
- Feed animated back to the top with the sponsored card and `Discover.` heading visible.

Automated verification:

- Widget test scrolls, taps `ARTTASTE`, and asserts the scroll offset returns to 0.

---

## 7. Profile Photo — Feasibility Finding (Not Implemented)

### Current architecture

- `UserProfile` has no photo/avatar field.
- Profile and profile-design screens have no image picker or photo UI.
- `pubspec.yaml` has no `firebase_storage`, `image_picker`, or file-picker dependency.
- Firebase options contain a storage-bucket string, but the project has:
  - no Firebase Storage dependency;
  - no `storage.rules` in the actual project;
  - no storage emulator configured.
- R2 is currently public artwork delivery only.
- The only R2 write path is `data/scripts/migrate_images_to_r2.py`, using server-side environment credentials.
- The FastAPI service exposes only recommendation and health routes; there is no upload or presign endpoint.
- The R2 bucket is used as a public delivery bucket; no CORS/private-object configuration for user uploads exists in the repository.
- No safe client-side R2 write path exists, and adding credentials to Flutter is prohibited.

### Why no implementation was added

- A temporary local file path would not be persistent and was explicitly prohibited.
- A public unauthenticated upload endpoint would be insecure.
- Embedding R2 credentials in Flutter would expose secrets.
- Implementing presigned R2 uploads would require R2 infrastructure/CORS/private-bucket changes that are outside the approved scope.
- Firebase Storage would require a new dependency, storage rules, emulator/production configuration, and plan verification; changing Firebase production configuration is prohibited.

### Safest options before implementation

1. **Firebase Storage with Firebase Auth**
   - Add `firebase_storage`, Storage rules restricted to `request.auth.uid`, file type/size validation, and a profile `photoUrl`.
   - Must first confirm the current Firebase plan permits the intended usage without Blaze.
   - Requires explicit approval for Firebase Storage setup.

2. **Server-generated R2 presigned PUT**
   - Authenticated FastAPI endpoint generates a short-lived signed URL for `profiles/{uid}/{uuid}.jpg`.
   - Secrets stay server-side; bucket/CORS/upload rules are configured explicitly.
   - Requires R2 infrastructure approval and validation/rate limits.

3. **Defer the feature**
   - Keep the transparent palette icon placeholder unchanged.
   - This is the current state.

No photo picker, placeholder local path, public upload endpoint, or credential exposure was added.

---

## 8. Regression and Test Results

```text
Flutter tests:       168 passed
Backend tests:        72 passed
Data tests:          135 passed
Firestore rules:      46 passed
Flutter analyze:     No issues found
Debug APK build:     SUCCESS
```

Comparison with the Phase 6.3 baseline:

| Suite | Baseline | Phase 7 |
|---|---:|---:|
| Flutter | 164 | **168** |
| Backend | 68 | **72** |
| Data | 135 | **135** |
| Rules | 46 | **46** |

No coverage was reduced.

New automated coverage:

- Excluded artwork types absent from every feed section.
- Feed section caps and total feed bound.
- No duplicate artwork IDs across sections.
- Scroll-to-top via the pinned ArtTaste title.
- Every template has five distinct palette backgrounds.
- All 25 combinations render at 320 px without overflow.
- Selected artwork type ranks ahead of other media.
- Liked painting portrait does not boost photography/printmaking portraits.
- Liked similarity is secondary and cannot create a positive score from an explicit-preference miss.
- Interaction repository separates liked and disliked IDs.
- Existing dislike filtering, fallback, Hidden Gems, new-user behavior, and end-of-feed tests still pass.

---

## 9. Physical Device Verification

Device: `24117RN76O` / Android SDK 36  
App: `com.arttaste.arttaste` 1.0.0

Verified:

- Feed loads on first attempt.
- For You recommendations are painting-led for the demo profile.
- Sculpture excluded.
- Temporary Photography preference visibly changed the next feed.
- Preferences restored to painting/nature/landscape.
- Feed bounded and reached its end state.
- Header remains visible and returns feed to top.
- Profile palette visibly changes for all five templates.
- Profile save returns to profile.
- Artwork detail opened successfully during the theme checks.
- Existing login/logout, like, save, dislike, and pagination behavior was not regressed by these changes.

Not separately re-performed in this phase:

- Full logout/login matrix.
- Like/save/dislike taps on the demo account (to avoid altering the demo interaction set).
- iOS build.

---

## 10. Data Restoration

Demo account:

```text
Profile design: Minimal Gallery / Warm
Featured:       met_436657, met_436659, met_437683
Preferences:    painting; nature, landscape
Excluded:       sculpture
```

Interactions:

```text
met_436657: like, saved
met_436659: like, not saved
met_437683: like, saved
met_459054: dislike
```

- Profile design restored after palette checks.
- Preferences restored after the Photography test.
- No interactions were changed by Phase 7.
- Existing safe test account remains; **not deleted**.
- Auth users: **2**.
- No data reset or production Firebase write.

---

## 11. Remaining Limitations

1. Profile photo upload is blocked by the missing secure/free upload path documented above.
2. Explicitly excluded types are hard-filtered; non-excluded media can still appear in diversity sections. The selected type is a strong priority, not an exclusive filter.
3. Liked similarity is deliberately conservative: same type plus shared theme/movement, capped at 0.06 and only when explicit preferences already match.
4. Physical palette verification used contrasting palettes for each template; the exhaustive 25-combination matrix remains automated.
5. No iOS device verification.
6. No deployment, Render, Firebase production, billing, R2, commit, or push action was performed.
7. No profile photo implementation should be started until one of the approved storage paths is selected.
