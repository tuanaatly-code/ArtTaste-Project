# Updated Implementation Plan

## 1. Approved scope changes

The following changes supersede the earlier plan:

| Area | Decision |
|---|---|
| Platform | Cross-platform Flutter project for **Android and iOS**. Android is the primary local target on Windows. iOS compatibility is maintained but built/tested on macOS. |
| Dataset | **120 validated artworks** for the initial version. Quality, image URLs, and attribution take priority over quantity. |
| Core priority | Authentication, onboarding, personalized recommendations, interactions, artwork details, basic Explore, and dynamic My Art Taste. |
| Sponsored content | A small number of clearly labeled sample entries. No payment flow or advertiser dashboard. |
| Implementation strategy | Stable integrated application first. If time runs short, reduce secondary features before touching personalization. |
| Documentation | Architecture, data flow, and decisions are documented as the project proceeds. |

## 2. Definition of done for the MVP

A clean install must support this complete journey:

1. Register with email and password.
2. Log out and log back in; the session persists.
3. Complete or skip onboarding.
4. Edit preferences and excluded artwork types later.
5. Browse a personalized Home feed.
6. Open an artwork detail screen.
7. Like, dislike, save, and explicitly skip artworks.
8. See recommendations change after interactions.
9. See a data-driven My Art Taste profile.
10. Browse Explore by movement, type, and period.
11. See saved artworks after restarting the app.
12. See at least one clearly labeled sponsored sample that respects exclusions.
13. Complete the journey on Android. The iOS project remains buildable on macOS.

## 3. Delivery schedule

Dates assume full-time work starting 17 November 2026. If availability is lower, the cut list applies immediately.

| Dates | Phase | Deliverable | Exit criteria |
|---|---|---|---|
| **17–19 Nov** | Phase 0: foundation | Flutter 3.50 + Android SDK installed locally; Git repository; Flutter app for Android/iOS; FastAPI health service; Firebase rules/index drafts; architecture docs | `flutter doctor` reports a usable Android toolchain; app builds; Python tests pass; repository is clean |
| **20–21 Nov** | Phase 1: dataset pipeline | Met Open Access CSV ingestion; normalization; 120-work curation; rights validation; image URL checks | 120 artworks in a reviewed CSV with title, artist, type, source, image URL, license, and attribution; no fabricated fields |
| **22–23 Nov** | Phase 2: identity and onboarding | Firebase project configuration; registration/login/logout; user document; onboarding UI; preference editing; exclusions | A new user can register, onboard, restart, and see the saved profile; two users cannot read each other's data |
| **24–26 Nov** | Phase 3: catalog and interactions | Firestore seed; Explore; artwork detail; image fallback; like/dislike/save/skip; Saved | A user can browse, interact, restart, and see saved state; repeated taps do not create duplicate interactions |
| **27–29 Nov** | Phase 4: recommendation core and API | Pure Python scorer; interaction-derived affinities; exclusions; diversity; quotas; FastAPI endpoints; token verification | Unit tests prove that preferences and interactions change ranking; excluded types never appear; API rejects missing/invalid tokens |
| **30 Nov–2 Dec** | Phase 5: integrated personalization | Home feed connected to API; feedback loop; My Art Taste screen; empty/error/loading states | The feed visibly changes after likes/saves/dislikes; taste profile updates; no repeated artwork in a session |
| **3–4 Dec** | Phase 6: sponsored and hardening | Labeled sample sponsored entries; relevance and exclusion checks; responsive layout; accessibility basics; bug fixes | Sponsored entries are distinguishable, relevant, and never bypass exclusions; no broken-image screens |
| **5–6 Dec** | Phase 7: release candidate | Cloud Run deployment if possible; end-to-end device test; release APK; demo script | Clean-install journey passes; APK installs on a physical device; API is reachable from the device |
| **7 Dec** | Buffer | Release-blocking fixes only | Demo ready |

**Status update — 18 November 2026:** Phases 0–5.3 are implemented locally.
The final Met dataset contains 120 validated artworks from 29 canonical
artists. The Flutter app has authentication, onboarding, catalog/detail,
authenticated recommendations, owner-scoped like/dislike/save, and saved works.
Backend token verification and Firestore repository integration are in place;
no production deployment has occurred.

### Phase gates

- **23 November:** identity + onboarding + 120-work dataset must be usable. If not, freeze dataset enrichment and use the validated subset.
- **29 November:** recommendation API must work locally and pass core unit tests. If not, reduce Explore/sponsored polish before touching scoring.
- **4 December:** feature freeze. Only bug fixes and demo-critical work after this date.

## 4. Priority tiers

### Tier 1 — must ship

- Email/password registration, login, logout, persistent session.
- Onboarding for movements, artwork types, colors, themes, and periods; skip and edit.
- 120 validated artworks with valid image URLs and attribution.
- Home feed with personalized ranking.
- Like, dislike, save, and explicit skip.
- Recommendation results that change based on preferences and interactions.
- Artwork detail screen.
- Basic Explore by movement, type, and period.
- Dynamic My Art Taste profile.
- Saved artworks.
- Clearly labeled sponsored sample.
- Loading, empty, and error states.
- Android release build.
- iOS project folder maintained and documented.

### Tier 2 — should ship if time permits

- Artist browsing inside Explore.
- Cloud Run deployment.
- More than 120 artworks.
- Improved recommendation explanations.
- Firestore rules test suite.
- Basic animations and transitions.

### Tier 3 — postponed

- iOS build and signing (requires macOS).
- Payments and advertiser dashboard.
- Social features.
- Deep-learning recommendations.
- Advanced analytics.
- Localization.
- Account deletion workflow.
- Admin UI.
- Rich artist biography pages.

## 5. Risk controls

| Risk | Control |
|---|---|
| Deadline too short | Freeze features on 4 December; cut Tier 2/3 before touching Tier 1 |
| Dataset rights or image failures | Public-domain/CC-first policy; validate every image URL; keep a 120-work floor |
| AIC API access failure | Met Open Access CSV is the primary source; AIC is optional |
| Flutter/Android setup blocks progress | Install local SDKs under `tools/`; use a physical Android device if the emulator is unavailable |
| iOS cannot be verified on Windows | Keep shared Dart code platform-neutral; document macOS/Xcode steps; do not claim iOS is tested |
| Recommendation quality with 120 works | Exploration fallback, artist-diversity cap, 30-day viewed window, clear empty states |
| Security mistakes | Owner-only rules, server-only Admin SDK, emulator tests |
| Sponsored content appears deceptive | Clearly label demo entries; do not imply a real artist paid |

## 6. Working agreement

- Implement one module at a time.
- Before each module: state purpose, dependencies, and expected behavior.
- After each module: run the relevant tests and report actual results.
- Never claim a feature works without running it.
- If a fix is needed, fix the cause rather than hiding the error.
- Update this plan when a scope or architecture decision changes.

## 7. Phase 5.4 — ArtTaste Discovery Experience

**Status: planning only.** No Phase 5.4 UI, feed, recommendation, or ingestion
code has been implemented. The working Phase 5.3 authentication, onboarding,
profile, recommendation, interaction, saved-work, and catalog behavior must be
preserved.

### 7.1 Product direction

ArtTaste is evolving from a preference-based recommendation application into a
personalized art discovery platform. Recommendation remains the entry point;
discovery is the reason to return.

The three discovery principles are:

1. **Familiarity** — relevant works connected to established preferences.
2. **Exploration** — unfamiliar artists and works with meaningful connections
   to the user's taste.
3. **Serendipity** — unexpected works outside the user's usual preferences.

The guiding principle is:

> Personalization should be a starting point for discovery, not a boundary that
> traps users inside their existing preferences.

The original Turkish product statement is:

> "Bir kişi testi yaptıktan sonra uygulamada kalmasının asıl nedeni keşif
> olmalı."

English presentation translation:

> After completing the test, the main reason a person should stay in the app is
> discovery.

Long-term differentiation, not yet implemented:

- an editorial-style personalized art feed;
- discovery beyond familiar preferences;
- emerging and independent artist discovery;
- artist and curator contributions;
- source-independent artwork ingestion;
- explainable recommendations;
- user feedback that improves personalization.

### 7.2 Current architecture assessment

| Area | Current state | Implication for Phase 5.4 |
|---|---|---|
| Flutter feed | Implemented in `RecommendationFeedScreen`: one vertical list of recommendation cards backed by one `recommendationFeedProvider` | Needs a modular section contract; do not keep adding section-specific logic to one screen |
| Flutter onboarding | Text option chips driven by the existing `OnboardingSteps` vocabulary | Can be made visual without changing Firestore values |
| Artwork images | Shared `ArtworkImage` uses `cached_network_image` with placeholder/fallback; physical testing exposed placeholder rendering | Image delivery and fallback are deadline-critical and must be verified independently |
| Flutter interactions | Like, dislike, save, saved list, and detail route already exist | Preserve controls and state in the redesigned feed |
| Recommendation API | One authenticated `GET /v1/recommendations`; loads profile, catalog, dislikes, scores, diversifies | Keep scoring unchanged for the deadline; candidate generation is a later backend phase |
| Data model | 120 artworks / 29 artists with controlled preference vocabulary and stable IDs | Do not add fields or taxonomy values until the ingestion/moderation design is approved |
| Ingestion | One canonical JSON pipeline with idempotent Firestore seeding and source/rights validation | Generalize only through a separate, reviewed ingestion layer |
| Testing | Backend, Flutter, rules, and physical-device checks exist | Add feed/onboarding contract tests without weakening current tests |

### 7.3 Priority tiers

#### Immediate MVP improvements for 7 December 2026

These are the only Phase 5.4 items that should be implemented before the
deadline:

1. **Image reliability and editorial presentation**
   - Diagnose and fix the current image placeholder failures.
   - Use appropriately sized, cached images.
   - Keep graceful fallbacks when an image is unavailable.
2. **Visual onboarding**
   - Movements: representative artwork thumbnail plus label.
   - Artwork types: representative artwork image plus label.
   - Colors: visual palettes mapped to the existing color values.
   - Preserve multiple selection, empty-category behavior, loading, fallback,
     accessibility, and the current Firestore vocabulary.
3. **Editorial For You feed**
   - Replace the single generic card list with a visually editorial, vertically
     scrollable feed.
   - Keep the existing recommendation data and interaction controls.
   - Add clear hierarchy, varied image/card composition, generous whitespace,
     and the existing palette/typography.
4. **“Why this artwork?”**
   - Surface the existing explanation from the recommendation response.
   - Do not invent explanations when the backend did not provide a match.
5. **Modular section foundation**
   - Introduce reusable section contracts and rendering.
   - Populate **For You** from the existing recommendation endpoint.
   - Do not show empty or fabricated “Beyond the Familiar”, “Emerging Voices”,
     or “Explore a Feeling” content just to fill the screen.
6. **Regression preservation**
   - Authentication, profile creation, onboarding completion, dislike
     filtering, saved works, artwork detail, and sign-out/sign-in must continue
     to work.

#### Architecture improvements required for future scale

These are planned as separate reviewable phases and should not block the
7 December demo unless a deadline-critical dependency emerges:

- Feed section contracts, independent section providers, and reusable layouts.
- Candidate-generation and ranking-separation architecture.
- Ingestion adapters, provenance validation, and moderation states.
- Image/CDN and catalog-scale performance work.
- Recommendation evaluation harness and offline metrics.
- Artist/curator contribution model.

#### Long-term product features

Not required for the current submission and must not be described as
implemented:

- Emerging and independent artist discovery program.
- Artist and curator contributions/portfolios.
- Museum API, open-dataset, artist-submission, and curator-source ingestion.
- Editorial curation tools.
- Separate Quick Discovery swipe mode.
- Advanced personalization and learning-to-rank.
- Artist dashboards, payments, social features, or an admin UI.

### 7.4 Proposed feed and visual direction

The For You experience should read as an **independent art publication**, not a
generic social feed or an Instagram clone. The visual direction is:

- generous whitespace and a calm editorial rhythm;
- large, high-quality artwork imagery;
- varied image sizes and card compositions rather than one repeated card;
- strong typography and clear hierarchy;
- artwork, artist, and discovery context treated as equally important;
- the existing ArtTaste paper, ink, accent, and muted palette.

The feed should be composed of independent, reusable sections rather than a
single monolithic list.

```text
DiscoveryFeed
  ├── ForYouSection
  │     └── existing authenticated recommendations
  ├── BeyondTheFamiliarSection   (future)
  ├── EmergingVoicesSection      (future)
  └── ExploreAFeelingSection     (future)
```

Each section should expose:

- stable section ID and editorial title/subtitle;
- layout kind (feature, rail, grid, editorial pair);
- independently loaded item state;
- explicit empty/error policy;
- provenance/explanation metadata where available;
- no requirement that every section be populated.

The main feed is a single vertical scroll. Horizontal carousels may appear
inside a section. Artwork cards open details; like, dislike, save, and the
“Why this artwork?” affordance remain accessible. Do not add conflicting
horizontal swipe navigation to the vertical feed. A separate Quick Discovery
mode is deferred.

### 7.4.1 Discovery status labels (planned)

Artwork cards in the vertical discovery feed may show three **independent,
evidence-backed** status labels. They improve discovery transparency; they do
not establish an artist's worth, living status, or recommendation priority.

#### Recent work

- Means the artwork's production date falls within the configured
  recent-production period, initially **2000–2026**.
- Describes the **artwork's production date**, not the artist's current
  activity or career stage.
- Does not imply that the artist is alive or emerging.
- Must be hidden when the production date is missing or cannot be verified.
- The period is configuration, not a permanent assumption about every source.

#### Active artist

- Means reliable evidence supports recent artistic activity by the artist.
- Credible evidence may include recent works, exhibitions, official gallery
  profiles, or other credible institutional sources.
- A birth date or living status alone is **not** sufficient.
- The displayed label must be tied to a specific evidence basis and source.

#### Emerging artist

- Means reliable evidence supports the artist being at an emerging stage of
  their career.
- Age, birth year, artwork date, and limited museum representation alone are
  **not** sufficient evidence.
- Requires documented evidence and a traceable source.
- Do not infer the label from a young-looking artist, recent artwork, or a small
  number of museum objects.

#### Feed presentation

- Display applicable labels on artwork cards in the vertical discovery feed.
- Keep labels visually subtle and secondary to artwork imagery and title.
- Tapping a label opens a short explanation of its meaning.
- Labels are independent; an artwork may show more than one applicable label.
- Hide a label when evidence or verification is insufficient.
- Never present unverified candidate statuses as confirmed facts.
- Labels should share the existing editorial identity and not dominate the
  artwork image or metadata hierarchy.

#### Data and verification principles

These statuses must eventually be supported by structured metadata, but this
phase does not introduce a final Firestore schema. Minimum future requirements:

| Requirement | Purpose |
|---|---|
| Status type | `recent_work`, `active_artist`, or `emerging_artist` |
| Verification status | Pending, verified, or rejected |
| Evidence/source URL | Traceable supporting source |
| Evidence description or basis | Short explanation of why the status applies |
| Verification date, where available | When the evidence was checked |

Additional requirements for future design:

- Status metadata must distinguish artwork-scoped (`recent_work`) from
  artist-scoped (`active_artist`, `emerging_artist`) assertions.
- Only verified statuses may be publicly displayed as facts.
- Pending/rejected candidates must not appear as confirmed labels.
- Evidence and attribution must be retained when records are migrated or
  re-imported.
- No artist records or evidence may be fabricated.

#### Discovery and recommendation implications

- These labels must **not automatically alter recommendation scores or
  weights**.
- They may later support discovery sections such as **Emerging Voices**.
- Preserve the distinction between artwork recency, artist activity, and career
  stage.
- Do not imply that all recent works belong to emerging artists.
- The existing **Familiarity**, **Exploration**, and **Serendipity** principles
  remain unchanged.

This is a future feed enhancement after the image/onboarding/feed foundation.
It is not claimed as implemented and should not be added to the deadline scope
until verified metadata exists. There is no conflict with the planned
Emerging Voices section: labels explain evidence, while recommendation sections
decide presentation and ranking separately.

### 7.5 Visual onboarding mapping

The persisted vocabulary remains the controlled vocabulary in
[the data model](02-data-model.md). The visual layer maps to it; it must not
silently persist new values.

| Onboarding dimension | Visual treatment | Existing values used |
|---|---|---|
| Movements | Representative artwork thumbnail per movement, label always visible | Existing movement values documented in `02-data-model.md` |
| Artwork types | Representative artwork image per type | `painting`, `photography`, `sculpture`, `drawing`, `printmaking`, `digital_art` |
| Colors | Palette tiles mapped to existing color tags | `warm`, `cool`, `pastel`, `dark`, `neutral` |

Proposed palette mapping for review, not yet implemented:

- Warm & earthy → `warm`, `neutral`
- Cool & muted → `cool`, `pastel`
- Bold & vibrant → `warm`, `cool`
- Monochromatic → `dark`, `neutral`

Digital Sculpture is **not** a supported artwork type in the current
vocabulary and must not be introduced only in the UI.

Representative images must come from verified catalog artworks with known
licensing, not random stock images. Each option needs a fallback image state,
and onboarding must avoid downloading full-size images unnecessarily.

### 7.6 Recommendation evolution

The current content-based scorer and its weights remain unchanged for the
deadline. The proposed future architecture is two-stage.

#### Candidate generation

Future candidate sources:

- similar artworks;
- other works by liked or saved artists;
- artists connected through style, theme, or visual characteristics;
- recently added works;
- emerging artist collections;
- unfamiliar works related to the user's taste.

Candidate generation must remove excluded types and disliked works before
ranking and deduplicate stable artwork IDs.

#### Ranking signals

Future ranking should evaluate separate signals:

- taste similarity;
- artist diversity;
- novelty;
- exploration potential;
- user feedback;
- metadata confidence;
- recency where relevant.

The goal is not to maximize similarity alone. Do not introduce arbitrary
weights. Proposed signals require offline evaluation, deterministic tests, and
a documented experiment before any production scoring change.

### 7.7 Source-independent ingestion design

The existing 120-artwork canonical catalog and stable IDs are preserved. The
ingestion design is **not implemented** in this phase.

Proposed separation:

1. **Source adapters** normalize museum APIs, open datasets, artist
   submissions, and curator additions into a common submission shape.
2. **Rights/licensing gate** requires explicit source attribution, license,
   and reuse permission before publication.
3. **Moderation layer** supports pending, verified, and rejected submissions.
4. **Canonical publication** writes only approved records to the existing
   `artworks` and `artists` collections with stable IDs.

Field decisions:

| Field | Placement | Decision |
|---|---|---|
| `sourceType` | Canonical published artwork plus source metadata | Proposed for approval; not added now |
| `sourceUrl` | Canonical artwork | Already present; preserve |
| `license` | Canonical artwork | Already present; required for publication |
| `verificationStatus` | Moderation/submission layer for pending/rejected; published canonical record may expose verified status | Proposed; not added now |
| `artistType` | Artist record | Already present; preserve |
| `tags` | Ingestion/moderation until taxonomy review | Do not add blindly |
| `artistId` | Canonical artwork/artist relationship | Already present; preserve |

Artist-submitted images must never be assumed reusable. Pending/rejected
submissions must not appear in the public catalog or recommendation engine.
The recommendation service must consume normalized canonical records, not
source-specific APIs.

### 7.7.1 Commons canonical pilot adapter

A separate dry-run adapter,
`data/scripts/build_commons_canonical_pilot.py`, converts the Commons image
manifest into canonical artwork/artist records without changing the Met
dataset:

- 15 manifest records → **12 eligible artworks / 4 artists**.
- Excludes Slava Ostap's two tape-art records and Marie Hanlon's
  book/installation record because their types are not supported.
- Preserves source, source image, file page, file ID, license, license URL,
  attribution, credit line, and redistribution/share-alike metadata.
- Leaves `colors` and `themes` empty and `artMovement` null instead of
  inferring them from Commons categories.
- Leaves `imageUrl` null before R2 migration; it never fabricates a delivery
  URL.
- Uses deterministic proposed IDs, validates duplicates/references, and writes
  a review-only report outside the canonical dataset.

This is the immediate integration path. It does not change scoring, the Met
dataset, Firestore rules, or Firestore records.

The separate `data/scripts/import_catalog.py` validates the adapter report and
supports a read-only Emulator plan. Actual writes are gated to
`demo-arttaste`, a loopback Firestore Emulator, `AnonymousCredentials`, and a
non-Commons delivery `imageUrl`; no-overwrite is the default. Until R2 supplies
delivery URLs, the 12 records remain a dry-run/import-ready pilot only.

`data/scripts/merge_r2_patch.py` closes the R2-to-importer handoff: it merges a
migration patch into a separate full Commons catalog, rejects unknown IDs and
incomplete/invalid provenance, and leaves the original catalog and patch
untouched. Partial patches remain valid for the first one-image step; a full
12-record patch passes the importer's delivery-URL validation.

### 7.8 Ordered implementation phases

| Order | Phase | Scope | Gate |
|---|---|---|---|
| 1 | 5.4.1 | Product documentation and roadmap (this phase) | User review |
| 2 | 5.4.2 | Image reliability and visual onboarding | Existing tests plus onboarding interaction tests |
| 3 | 5.4.3 | Editorial For You feed shell and existing recommendation cards | Existing recommendations render; no feature regression |
| 4 | 5.4.4 | Feed section contracts and “Why this artwork?” | Sections are independently populated; empty sections hidden |
| 5 | 5.4.5 | Candidate generation/ranking design and prototype, behind tests | No change to current production scorer until evaluated |
| 6 | 5.4.6 | Ingestion adapters, rights gate, moderation model | No fake data; canonical schema approval required |
| 7 | 5.4.7 | Artist/curator contribution experience | Separate product review |

### 7.9 Deadline schedule

The 7 December deadline takes priority over architecture expansion.

| Dates | Work |
|---|---|
| 21–23 Nov | Documentation and roadmap; review |
| 24–28 Nov | Image reliability and visual onboarding |
| 29 Nov–2 Dec | Editorial For You feed with existing recommendations |
| 3–4 Dec | Feed section contracts, Why this artwork, accessibility and image polish |
| 5–6 Dec | Release-candidate verification on the physical device |
| 7 Dec | Release-blocking fixes only |

If time is short, keep the working For You recommendation feed and cut
unpopulated section shells before cutting onboarding, interactions, or
recommendation reliability.

### 7.10 Risks and dependencies

| Risk | Control |
|---|---|
| Image placeholders remain | Fix and verify image loading before feed polish; keep fallback states |
| Visual vocabulary drift | Map visuals to existing values; require schema review before new values |
| Fake or misleading sections | Hide sections without real data; no placeholder recommendations |
| Onboarding image weight | Use cached thumbnails, appropriate sizes, and fallbacks |
| Recommendation regression | Keep current scorer frozen until a separately tested evolution phase |
| Ingestion rights mistakes | Rights/licensing gate and moderation states before publication |
| Deadline pressure | Prioritize image reliability, visual onboarding, and existing recommendations over future sections and ingestion |
| iOS remains unverified | Maintain cross-platform widgets; do not claim iOS testing |
| Emulator-only integration | No production data or deployment without explicit approval |
