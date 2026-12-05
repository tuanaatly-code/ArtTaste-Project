# ArtTaste
## Personalized Art Discovery Application

**Final Project Report**  
**December 2026**

A Flutter, Firebase and FastAPI project for personalised museum-art discovery.  
Computer Engineering Undergraduate Final Project

---

## 1. Abstract

ArtTaste is a mobile art-discovery application designed to turn a short taste questionnaire into a personal route through museum collections. Instead of presenting a generic list of famous works, ArtTaste asks a new user which movements, media, colors, subjects, and historical periods they are drawn to, then uses those explicit choices to build a personalised Discover feed. Likes, dislikes, and saved works provide additional signals, while a visible explanation on each recommendation keeps the logic understandable.

The product combines a Flutter client, Firebase Authentication and Cloud Firestore, a FastAPI recommendation service deployed on Render, and public-domain or openly licensed artwork metadata and images from The Metropolitan Museum of Art, the Cleveland Museum of Art, and the Art Institute of Chicago. The final catalog contains **144 artworks by 49 artists**, including **62 paintings**. The source is accompanied by 182 Flutter tests, 72 backend tests, 172 data tests, 51 Firestore rules tests, a clean Flutter analysis, and a production-configured Android APK.

The project demonstrates that a transparent, metadata-driven recommender can support a polished cultural-discovery experience without pretending to be a machine-learning system. It also exposes the limits of open-access coverage: some movements and media remain sparse, and the product now hides or marks those areas rather than promising results that do not exist.

---

## 2. Introduction and Project Motivation

Museum collections are enormous, but most digital visitors encounter the same small set of highlights. A user who is curious about a particular period, subject, or visual mood often lacks a way to translate that curiosity into a meaningful starting point. Generic popularity rankings cannot explain why a work appears, and search interfaces require prior knowledge of artist names or titles.

ArtTaste approaches the problem from the opposite direction. It begins with a lightweight, visually guided conversation about taste, then uses the resulting preferences to narrow a curated catalog. The aim is not to replace curatorial expertise or to create a universal recommendation engine. The aim is to make the first five minutes of art discovery feel intentional, legible, and personal.

The project has three goals:

1. Build a complete mobile product with authentication, onboarding, discovery, artwork detail, collections, and profile customization.
2. Use genuine, attributable artworks and a recommendation process that can be explained.
3. Be honest about catalog coverage, image rights, and the difference between a course demonstration and a consumer service.

---

## 3. ArtTaste: Concept and Main Objectives

ArtTaste is a **personalised art discovery space**, not only an artwork recommender. Recommendation is the entry point; exploration is the reason to return.

The experience is organized around three principles:

- **Familiarity:** show works connected to the user’s stated interests.
- **Exploration:** introduce unfamiliar artists and works that still have a meaningful link to those interests.
- **Serendipity:** offer a small number of works outside the user’s usual categories, without disguising them as preferences.

The current product implements explicit preference–based recommendation, interaction signals, Hidden Gems, a sponsored demonstration placement, and a customizable personal profile. It does not yet implement social profiles, follower graphs, or a production advertising marketplace.

---

## 4. Main Features and User Experience

| Area | Current experience |
|---|---|
| Authentication | Email/password sign-up, sign-in, session restoration, sign-out |
| Onboarding | Six steps: movements, artwork types, colors, themes, periods, exclusions |
| Discover | Personalised For You feed, Hidden Gems, additional discovery sections |
| Artwork detail | Title, artist, date, medium, source museum, credit, license, actions |
| Interactions | Like, dislike, save/unsave, with owner-scoped persistence |
| Profile | Identity summary, taste preferences, saved/liked counts, featured works |
| Customization | Five templates and five accent palettes; theme-aware profile rendering |
| Sponsored content | Clearly labelled demonstration placement, separated from organic ranking |
| Error/loading states | Placeholders, retry states, image fallbacks, graceful empty states |

### Onboarding and preference selection

The onboarding flow is deliberately short. Each step presents a small set of visual options and allows multiple selections. The final step lets the user exclude artwork types they do not want to see. Preferences are stored independently from inferred interaction behaviour, so the user can understand and edit what the system believes they asked for.

### A typical session

1. The user creates an account and completes onboarding.
2. Discover loads a bounded, personalised set of works.
3. The user opens an artwork and can see why it was recommended.
4. A like, dislike, or save changes future recommendations.
5. My ArtTaste shows the user’s evolving identity, preferences, and featured works.
6. Profile Design lets the user turn the profile into a more personal visual space.

![ArtTaste Discover feed](arttaste-feed.png)

*The Discover feed on the physical Android device. The screenshot is from the actual application and contains no account details.*

---

## 5. Personalised Art Discovery

### Preference model

The recommendation process uses five explicit categories:

- **Movements:** Impressionism, Post-Impressionism, Cubism, Expressionism, Abstract Art, Baroque, Renaissance, and others.
- **Artwork types:** painting, photography, sculpture, drawing, printmaking, and digital art.
- **Colors:** warm, cool, pastel, dark, and neutral.
- **Themes:** nature, portrait, architecture, landscape, abstract, mythology, and everyday life.
- **Periods:** Renaissance, Baroque, 19th century, modern, and contemporary.

Only categories that the user selected are treated as positive signals. An empty category means “not selected,” not “the user dislikes this category.” Excluded artwork types are removed before scoring. This distinction prevents the app from over-interpreting a partial questionnaire.

### Recommendation logic

The service is deterministic and rule-based. It does not use an external machine-learning model. Each candidate receives a weighted score from matching categories; an explicitly selected artwork type receives a priority boost so that a user who asks for paintings is not shown mostly prints. Explicit exclusions and disliked artworks are removed. Liked works contribute a small secondary similarity signal. A per-artist cap of two works preserves diversity in the returned set. A cold-start fallback provides a coherent feed when preferences or interactions are sparse.

The system deliberately keeps recommendation explanations visible. A card can say that it matched a movement, a type, a theme, or a similarity signal; it does not present a black-box “because you’ll love it” claim.

![Recommendation workflow](arttaste-recommendation-flow.svg)

*Recommendation workflow: explicit preferences, exclusions, interactions, scoring, diversity, and fallback.*

### Known ranking nuance

Cubism has seven works in the final catalog, five of them paintings. A simulated `Cubism + Painting` profile returns four matching works because the per-artist cap excludes the third Marsden Hartley painting. This is a deliberate diversity constraint, not a missing catalog record. The project documents it instead of changing the scoring to make a coverage number look better.

---

## 6. Artwork Catalog and Cultural Sources

The catalog is intentionally curated rather than scraped indiscriminately. Every record must have a source object, an artist relationship, a type, a movement or an explicit statement that none is assigned, a theme, a period where reliable, an image URL, a credit line, and a rights statement.

| Source | Contribution | Rights basis |
|---|---|---|
| The Metropolitan Museum of Art | Existing catalog plus 9 final painting additions | Open Access / CC0 |
| Cleveland Museum of Art | 8 additions | CC0 Open Access |
| Art Institute of Chicago | 7 additions | Public-domain records; AIC IIIF images |
| Wikimedia Commons / existing catalog | Existing public-domain works | Per-record public-domain metadata |

### Final catalog statistics

| Metric | Final value |
|---|---:|
| Artworks | **144** |
| Artists | **49** |
| Paintings | **62** |
| New works added in the final expansion | 24 |
| New artist records added | 20 |

### Coverage

| Category | Total | Paintings |
|---|---:|---:|
| Impressionism | 16 | 7 |
| Post-Impressionism | 20 | 11 |
| Cubism | 7 | 5 |
| Baroque | 20 | 12 |
| Renaissance | 15 | 9 |
| Abstract Art | 1 | 1 |
| Expressionism | 5 | 0 |
| Surrealism | 0 | 0 |
| Contemporary Art | 0 | 0 |
| Nature theme | 31 | 6 |
| Portrait theme | 56 | 31 |
| Abstract theme | 6 | 2 |
| Mythology theme | 10 | 5 |
| Everyday Life theme | 9 | 5 |

The coverage table is deliberately split between total works and paintings. A category with five sculptures does not satisfy a user who asked for paintings.

### Catalog limitations

- Abstract Art has only one work.
- Surrealism, Contemporary Art, Digital Art, and the Contemporary period have no catalog coverage and are hidden from new selections.
- Expressionism has five works but no paintings.
- Mythology and Everyday Life now each have five paintings, but remain marked as limited in the onboarding copy because the overall catalog is still small.

No artwork was relabelled by visual guesswork to fill a row. AIC image requests require both the normal User-Agent and `AIC-User-Agent`; that requirement is implemented only for AIC IIIF hosts.

---

## 7. Visual Identity, Profiles, and Customization

ArtTaste uses an editorial, warm-paper visual language: serif display type, restrained accent color, generous whitespace, and museum-style captions. The supplied gallery illustration is now the launcher icon. It is preserved as a 1254 × 1254 source and rendered into legacy and adaptive Android assets with a safe-area inset and a cream adaptive background.

Profile customization was expanded beyond a generic settings list. Users choose a template and an accent palette:

- Minimal Gallery
- Art Journal
- Vintage Museum
- Colorful Scrapbook
- Modern Curator

Each combination produces a visibly distinct page background. The design uses stronger tints than the earlier nearly invisible pastels, while keeping body text readable. Theme cards in the editor show the actual palette, and the saved profile uses the same mapping.

![Profile theme backgrounds](PHASE_15_THEME_SWATCHES.png)

*Every template/accent background in the final palette mapping.*

The profile also supports featured works selected explicitly by the user. Saved and liked works remain private unless featured. The profile editor has an always-visible back control, a Cancel action, reliable Android back handling, and a Save flow that returns to Profile. These navigation guarantees were added after a physical-device bug in which the return control could disappear.

---

## 8. System Overview and Technology Stack

| Layer | Technology | Product contribution |
|---|---|---|
| Client | Flutter / Dart | Single Android/iOS codebase and consistent UI |
| State/navigation | Riverpod, GoRouter | Reactive session/profile state and route guards |
| Authentication | Firebase Auth | Email/password identity and session restoration |
| Data | Cloud Firestore | Catalog, artists, profiles, owner-scoped interactions |
| Backend | FastAPI / Python | Authenticated recommendation API and scoring |
| Deployment | Render free web service | Public HTTPS backend endpoint |
| Images | Museum CDN/IIIF URLs | Source-specific delivery and attribution |
| Testing | Flutter test, pytest, Node test, Firebase Emulator | Product, API, data, and security verification |

![System architecture](arttaste-architecture.svg)

*ArtTaste system architecture. Museum images remain at their source institutions; catalog metadata is normalized in Firestore.*

The architecture keeps trust boundaries simple. The Flutter client reads the catalog and writes only owner-scoped profile/interaction data permitted by Firestore rules. The recommendation service verifies Firebase ID tokens with the Admin SDK and reads profile/catalog data server-side. Ordinary clients cannot write catalog records.

---

## 9. Testing, Evaluation, and Final Results

| Validation | Final result |
|---|---:|
| Flutter tests | **182 passed** |
| Backend tests | **72 passed** |
| Data tests | **172 passed** |
| Firestore rules tests | **51 passed** |
| Flutter analysis | **No issues** |
| Python compilation | **Passed** |
| Flutter dependency resolution | **Passed** |
| Final APK build | **Passed** |

The tests cover authentication and registration cleanup, profile persistence, theme mapping and contrast, onboarding availability, image headers and fallbacks, recommendation categories and diversity, Firestore owner rules, catalog validation, and staging datasets.

### Production and device evidence

- Production Firebase project: `arttaste-5f8bc`.
- Production catalog verified read-only: 144 artworks / 49 artists / 62 paintings.
- Render endpoint: `https://arttaste-recommendation-trial.onrender.com`.
- The production APK installed over the existing app with the matching debug certificate and without clearing data.
- Existing session restoration, themes, CMA/Met images, new catalog items, and authenticated recommendations were observed on the physical device.
- AIC image URLs and host-scoped headers were verified at HTTP level; direct AIC rendering was not forced because it would require changing the test account’s preferences.
- The final icon and Phase 18 navigation APK was rebuilt but has not yet been installed. Its back button and launcher icon therefore remain pending physical confirmation.

---

## 10. Limitations of the Current Version

1. **Coverage is uneven.** Abstract Art remains extremely limited; Surrealism, Contemporary Art, Digital Art, and the Contemporary period are empty.
2. **Painting-specific depth is not universal.** Expressionism has no paintings, and several themes have only a few.
3. **The recommender is rule-based.** It does not learn latent taste or use an LLM. Its strength is transparency, not open-ended intelligence.
4. **The artist-diversity cap reduces some exact-category results.** This is a deliberate trade-off.
5. **Render free-tier cold starts are slow.** The app has a longer timeout and loading state, but the first request can take close to a minute.
6. **Image delivery depends on museum hosts.** AIC’s header requirement and institutional rate limits are operational constraints.
7. **The final icon/navigation APK is not yet physically installed.** The previous production build was device-tested; the latest build awaits installation.
8. **This is a course demonstration, not a commercial service.** There is no production billing, advertising marketplace, or public social graph.

---

## 11. Future Vision and Development Opportunities

### A. Tumblr-inspired personal art profiles

ArtTaste profiles could become expressive personal art spaces rather than preference summaries. Future work could allow flexible layouts, richer background and typography controls, user-curated sections, personal notes and art-journal entries, and optional public/private presentation. The goal is to let a profile communicate an artistic identity rather than merely list checkboxes. These are proposals; the current profile offers templates, accents, featured works, and private collection data, but not free-form layouts or public profiles.

### B. More developed Hidden Gems

Hidden Gems currently surfaces underrepresented works connected to the user’s taste. A future version could add a dedicated discovery space, stronger editorial criteria, better balance between famous and lesser-known artists, themed selections, and explanations of why each work is a hidden gem. Editorial curation could sit alongside algorithmic selection rather than replacing it.

### C. Better sponsored content and cultural partnerships

Sponsored content is intentionally labelled and separated from organic ranking. Future development could support museum and gallery partnerships, exhibition promotions, sponsored editorial collections, and relevance based on declared interests. Any sponsorship must remain unmistakably labelled and must never masquerade as an organic recommendation. A real advertising marketplace and billing system are not implemented.

### D. Profile achievements and discovery milestones

The current profile shows an identity summary, preferences, featured works, and collection counts. Future achievements could include discovery milestones, movement or artist exploration badges, personal statistics, and optional progress indicators. These should encourage curiosity without turning ArtTaste into a competitive social network. No achievement system is implemented today.

### E. Recommendation and catalog expansion

The most concrete next step is broader, better-verified coverage: more abstract art, surrealism, contemporary art, digital art, and painting-specific works. A larger catalog could support richer explanations, more diverse artist recommendations, and a better balance between familiar and unfamiliar material. Expansion must preserve rights, attribution, and taxonomy accuracy.

### F. Community and editorial possibilities

Optional sharing of personal collections, curated thematic collections, art-related notes, artist stories, and carefully designed community features could deepen engagement. These ideas should be introduced slowly and should not turn the product into a generic social feed.

---

## 12. Conclusion

ArtTaste achieves a coherent, end-to-end art discovery experience: a user can create an account, express taste, receive explainable recommendations, inspect genuine artworks, save a private collection, and shape a personal visual profile. The final system is supported by a verified 144-work catalog, owner-scoped security rules, an authenticated backend, 477 automated tests across four suites, clean static analysis, and a production-configured Android build.

Its most important design decision is honesty. The app distinguishes explicit preferences from inferred signals, labels sponsored content, separates movements from themes, splits total coverage from painting coverage, and hides empty categories instead of pretending they work. That same honesty defines the remaining work: broader and more balanced collections, a more expressive profile, stronger Hidden Gems, thoughtful cultural partnerships, and a final physical verification of the latest icon and navigation build.

---

## 13. References

1. Flutter documentation — https://docs.flutter.dev/
2. Dart documentation — https://dart.dev/guides
3. Riverpod documentation — https://riverpod.dev/
4. GoRouter documentation — https://pub.dev/packages/go_router
5. Firebase Authentication documentation — https://firebase.google.com/docs/auth
6. Cloud Firestore documentation — https://firebase.google.com/docs/firestore
7. FastAPI documentation — https://fastapi.tiangolo.com/
8. Render documentation — https://render.com/docs
9. The Metropolitan Museum of Art Collection API — https://metmuseum.github.io/
10. The Met Open Access — https://www.metmuseum.org/hubs/open-access
11. Cleveland Museum of Art Open Access API — https://openaccess-api.clevelandart.org/
12. Art Institute of Chicago API — https://api.artic.edu/docs/
13. Firebase Security Rules — https://firebase.google.com/docs/rules
14. Cloudflare R2 documentation — https://developers.cloudflare.com/r2/
15. Project repository — https://github.com/tuanaatly-code/ArtTaste-Project

All URLs were accessed during project work completed in December 2026.
