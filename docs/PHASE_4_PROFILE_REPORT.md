# ArtTaste Phase 4 — My ArtTaste Profile Design

**Date:** 3 December 2026  
**Status:** Implemented, tested, and locally buildable  
**Scope:** Private My ArtTaste profile templates, accent choice, and explicitly featured artworks

---

## 1. Design Decisions

My ArtTaste now works as a personal, curated art space rather than a social profile.

Key decisions:

1. **Five predefined templates**, not a free-form canvas.
2. **One optional `profileDesign` map** inside the existing owner-only `users/{uid}` document.
3. **Explicit featured works**, never automatic publication of saved works.
4. **No public profile view**, username search, followers, photo upload, or social features.
5. **No new package or backend service**.
6. **Client-defined templates** so the look can evolve without a new API.
7. **Aggregate count queries** for profile counters instead of watching complete Saved/Liked lists.

The profile is still private: only the signed-in owner can read the user document, and there is no public profile route.

---

## 2. Templates Implemented

### Minimal Gallery

- Quiet icon-based header.
- Clean artwork grid.
- Generous spacing and restrained accents.
- Existing ArtTaste typography.

### Art Journal

- Warm paper background.
- Journal label, italic serif-style title, and personal note layout.
- Horizontal strip of slightly rotated, paper-framed artworks.
- More intimate, collected-journal feel.

### Vintage Museum

- Centered monogram and classical serif title.
- Thin rule and centered metadata.
- Framed artwork row with warm archival colors.
- Museum-label layout rather than a grid.

### Colorful Scrapbook

- Full accent-color header block.
- Rounded, playful artwork frames.
- Alternating pastel surfaces.
- More energetic visual rhythm.

### Modern Curator

- Dark header block and bold typography.
- Compact horizontal artwork strip.
- Minimal, gallery-guide layout.

All templates share the same existing profile functions below the visual areas: identity, preferences, collection access, preferences editing, and account controls. The templates change header treatment, typography hierarchy, artwork arrangement, decoration, and visual emphasis — not merely a background color.

---

## 3. Customization

Initial customization includes:

- **Template selection** among the five templates.
- **Accent palette**:
  - Warm
  - Cool
  - Pastel
  - Dark
  - Neutral
- **Featured artworks**:
  - Explicitly selected from the user's Saved and Liked works.
  - Up to **6** featured works.
  - Only selected IDs are stored in `profileDesign.featuredArtworkIds`.

A dedicated **Profile Design** screen provides:

- Template cards with descriptions.
- Accent swatches with accessibility labels.
- A private-work explanation.
- Artwork selection with bounded thumbnail decoding.
- Save feedback and error handling.

Not implemented in this phase:

- Custom cover/background image.
- Stickers or decoration zones.
- Curated collections.
- Free-form drag-and-drop.

These are deliberately deferred rather than approximated with unsafe or unrestricted editing.

---

## 4. Data Persistence Approach

### Stored shape

Inside the existing owner-only user document:

```text
users/{uid}
  profileDesign: {
    templateId: "minimal_gallery" | "art_journal" | "vintage_museum"
                | "colorful_scrapbook" | "modern_curator",
    accentId: "warm" | "cool" | "pastel" | "dark" | "neutral",
    featuredArtworkIds: [ "met_1", ... ]  // max 6
  }
```

### No migration

- The field is optional.
- Existing users without `profileDesign` receive `ProfileDesign.defaults`.
- No existing field is rewritten or migrated.
- Profile creation remains unchanged and does not require the new field.
- The first successful design save adds the optional map.

### Security rules

The local Firestore rules were extended to:

- validate the exact profile-design field shape;
- validate allowed template and accent IDs;
- reject unknown template IDs;
- cap featured works at six;
- keep the field owner-only.

Rules test result: **46 passed**.

This is an additive, optional schema extension rather than a migration. No production rules were deployed.

---

## 5. Privacy Considerations

- **Saved and liked artworks remain private by default.**
- A saved or liked work does not automatically appear in `featuredArtworkIds`.
- The design screen only offers the user's own Saved/Liked works as candidates.
- Featured works are stored only in the owner-only user document.
- There is no public profile, public artwork list, or profile-sharing route.
- Profile design does not expose saved/liked counts or interaction history to anyone else.
- No profile photos, usernames, followers, or friend requests were added.

The UI explicitly says:

> Only these selected works appear on your profile. This does not make your saved collection public.

---

## 6. Performance and Responsiveness

### Counts

The profile screen now uses:

```text
savedCountProvider  -> Firestore count aggregation
likedCountProvider  -> Firestore count aggregation
```

It no longer watches complete Saved/Liked interaction lists merely to display counts. Full lists are watched only on screens that actually display those works.

The counts are one-shot aggregates refreshed when the count provider is re-created; they are not a live total while the profile remains open. This trade-off avoids downloading full interaction documents.

### Images

- Featured images use `ArtworkImage`.
- Thumbnail decode width is bounded with `memCacheWidth`.
- Full-resolution featured images are not loaded.
- Artwork tap navigation reuses the existing detail route.

### Firestore

- Design customization is one optional map update.
- The profile loads its catalog only when featured IDs are present.
- The design screen reuses existing Saved/Liked providers only while editing.
- No new backend or database reads were introduced by template selection.

### Rebuild and layout

- Template and accent choices are local draft state until Save.
- The screen remains a single scrollable `ListView`.
- Featured layouts use responsive `Wrap` or bounded horizontal strips.
- All five templates were rendered at a **320 px-wide test viewport** without overflow.
- Existing Phase 2 image caching and Phase 3 Hidden Gems behavior remain intact.

---

## 7. Files Changed

### Profile design

- [profile_design.dart](arttaste/app/lib/features/profile/domain/profile_design.dart)
- [profile_appearance.dart](arttaste/app/lib/features/profile/presentation/profile_appearance.dart)
- [profile_design_screen.dart](arttaste/app/lib/features/profile/presentation/profile_design_screen.dart)
- [profile_screen.dart](arttaste/app/lib/features/profile/presentation/profile_screen.dart)
- [user_profile.dart](arttaste/app/lib/features/profile/domain/user_profile.dart)
- [user_profile_repository.dart](arttaste/app/lib/features/profile/data/user_profile_repository.dart)

### Navigation and counts

- [router.dart](arttaste/app/lib/app/router.dart)
- [interaction_repository.dart](arttaste/app/lib/features/interactions/data/interaction_repository.dart)
- [interaction_providers.dart](arttaste/app/lib/features/interactions/application/interaction_providers.dart)

### Rules

- [firestore.rules](arttaste/firebase/firestore.rules)
- [firestore.rules.test.js](arttaste/firebase/tests/firestore.rules.test.js)

### Tests and helpers

- [profile_design_test.dart](arttaste/app/test/features/profile/profile_design_test.dart)
- [profile_design_screen_test.dart](arttaste/app/test/features/profile/profile_design_screen_test.dart)
- [profile_screen_test.dart](arttaste/app/test/features/profile/profile_screen_test.dart)
- [fake_user_profile_repository.dart](arttaste/app/test/helpers/fake_user_profile_repository.dart)
- [fake_recommendation_interactions.dart](arttaste/app/test/helpers/fake_recommendation_interactions.dart)

No Render, deployment, R2, backend, or unrelated application files were changed.

---

## 8. Tests and Results

### Flutter

```text
159 passed
0 failed
Flutter analyze: no issues found
```

The suite increased from 147 to 159 with:

- 6 profile-design model tests.
- 6 profile-design screen/template/responsive tests.
- Existing profile, feed, interaction, auth, catalog, and onboarding tests still pass.

### Backend

```text
67 passed
```

### Data

```text
135 passed
```

### Firestore rules

```text
46 passed
```

The previous count was 43; three profile-design rule tests were added:

- valid owner design update;
- unknown template rejection;
- more-than-six-featured-works rejection.

### Build

```text
flutter build apk --debug
SUCCESS
```

Built with the existing local demo defines only. No remote release build or deployment was attempted.

Physical-device verification was not performed in this phase; the local services/device were not available for a live profile walkthrough.

---

## 9. Preserved Functionality

- Profile identity and preferences.
- Saved artwork functionality and privacy.
- Liked artwork functionality.
- Collection navigation.
- Preferences navigation and editing.
- Sign-out and login behavior.
- Existing auth state management.
- Existing profile loading, error, and retry states.
- Existing artwork detail navigation.
- Hidden Gems and For You behavior.
- Phase 2 image decoding/caching.
- Local demo workflow.

The existing profile tests were retained; the logout test was adjusted to scroll the now-taller profile before tapping, without changing behavior.

---

## 10. Known Limitations

1. **Production rules are not deployed.** The optional `profileDesign` field requires the updated rules in a future deployment; this phase does not deploy or alter production Firebase.
2. **No stickers, custom cover/background image, or curated collections yet.** These were intentionally deferred.
3. **Templates are client-defined** rather than remotely configurable.
4. **Counts are aggregate snapshots**, not live totals while the profile remains open. This avoids full-list reads.
5. **Featured selection source is Saved/Liked works only.** The design screen does not add a separate catalog search.
6. **No public profile or sharing** exists by design.
7. **No physical-device verification** in this phase.
8. If a previously featured artwork is removed from the catalog, it is not shown; the profile handles this with an unavailable-featured message.
9. Firestore rules verify featured IDs list size but do not verify that every ID exists; the read-only catalog and client filtering handle missing works safely.

---

## 11. Final Assessment

The initial My ArtTaste design system is implemented with:

- five genuinely different template layouts;
- template and accent customization;
- explicit, private featured artwork selection;
- optional owner-only persistence without migration;
- count-only profile queries;
- responsive, tested layouts;
- all existing profile and application tests passing.

No production data, R2 resources, Render configuration, or deployment state was changed. No commit or push was performed.
