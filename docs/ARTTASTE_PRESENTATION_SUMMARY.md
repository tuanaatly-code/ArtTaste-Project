# ArtTaste Classroom Presentation Summary

## 1. Purpose

ArtTaste is a personalized art-discovery application that helps users move beyond familiar artists and movements. The central idea is:

> Personalization should be a starting point for discovery, not a filter that restricts the user to existing taste.

The project was built as a local, Emulator-backed demonstration rather than a production deployment.

## 2. Main Features

- Email/password registration and login
- Six-step onboarding:
  - art movements
  - artwork types
  - color palettes
  - themes
  - historical periods
  - excluded artwork types
- Visual onboarding examples, including local representative images
- Personalized **For You** feed
- Discovery sections:
  - New to ArtTaste
  - Beyond the Familiar
  - Explore a Feeling
- Instagram-style artwork posts
- Like, dislike, save and detail interactions
- Artwork detail pages with attribution/licensing
- My Collection with Saved and Liked views
- My Preferences editing
- My ArtTaste profile
- Dynamic ArtTaste Identity based on saved preferences
- Clearly labelled demo sponsored artwork

## 3. Architecture in Simple Terms

```text
Flutter phone app
  ├── Firebase Authentication
  ├── Cloud Firestore
  ├── FastAPI recommendation service
  └── Cloudflare R2 artwork images
```

- **Flutter** provides the mobile UI.
- **Riverpod** manages application state.
- **GoRouter** controls navigation and auth redirects.
- **Firebase Auth** identifies the user.
- **Firestore** stores profiles, preferences, artwork/artist data and interactions.
- **FastAPI** reads the profile and catalog, applies the recommendation algorithm, and returns ranked results.
- **Cloudflare R2** delivers artwork images.

For the classroom demo, the phone connects to the laptop with USB and ADB reverse. The phone is not connecting to a public production server.

## 4. Recommendation System in One Minute

The scorer is deterministic and rule-based. It is **not machine learning or AI**.

The user's preferences are compared with artwork metadata across five weighted categories:

```text
Movement:       0.32
Artwork type:   0.25
Color:          0.18
Theme:          0.15
Period:         0.10
```

The score is a weighted sum over the categories the user selected:

```text
score = Σ(weight × category_match) / Σ(selected weights)
```

- Scalar fields match or do not match.
- Colors and themes use the fraction of selected values matched.
- Missing metadata contributes zero; it is not removed from the denominator.
- Artworks are ranked by score with deterministic tie-breaking.
- At most two works per artist are selected initially.
- Excluded artwork types and disliked artworks are filtered.
- Empty/low-signal cases use a deterministic fallback.
- For You is supported by separate discovery sections rather than a rigid filter.

### Useful example

Preferences:

```text
Painting + Nature + Landscape
```

For a painting whose themes include Landscape:

```text
type:      1.00 × 0.25 = 0.25
landscape: 0.50 × 0.15 = 0.075
score = 0.325 / 0.40 = 0.8125
```

For a painting with no matching theme:

```text
score = 0.25 / 0.40 = 0.625
```

This is why strong multi-preference matches appear before weakly related works.

## 5. ArtTaste Identity

The profile identity is also rule-based. It uses the actual saved preference values and the number of active preference dimensions, not raw option counts.

Priority examples:

1. No selections → **The Curious Beginner**
2. Four or more active dimensions → **The Eclectic Explorer**
3. Renaissance movement/period → **The Renaissance Romantic**
4. Nature/Landscape theme → **The Nature Seeker**
5. Abstract movement/theme → **The Abstract Thinker**
6. One focused movement → identity such as **The Dreamlike Wanderer** or **The Shape Shifter**
7. Color-led selection → **The Color Dreamer**
8. Otherwise → **The Open-Minded Explorer**

The identity updates when the saved profile changes.

## 6. Demo Preparation

### One-time

1. Connect the Xiaomi with USB.
2. Enable USB debugging and authorize the laptop.
3. Confirm the existing demo account and Emulator data are present.
4. Keep `firebase/emulator-data` intact.

### On demo day

1. Connect the phone to the laptop with USB.
2. Double-click `present.cmd`.
3. Wait for the Firebase and FastAPI windows to report ready.
4. The launcher configures ADB reverse, installs the debug APK, and opens ArtTaste.
5. Sign in with the existing demo account.

Services required on the laptop:

```text
Firebase Auth Emulator:      9099
Firestore Emulator:          8080
Emulator UI:                 4000
FastAPI:                     8000
```

Keep the service windows open throughout the demonstration.

If the phone reconnects, the ADB reverse mappings may need to be restored by running the launcher again.

## 7. Suggested Demo Sequence

1. Show the Discover header and the single **My ArtTaste** profile icon.
2. Open the profile and show:
   - email
   - ArtTaste Identity
   - preference summary
   - saved/liked collection access
3. Show **My Collection** with Saved/Liked views.
4. Open **Edit My Preferences** and point out explicit preference categories.
5. Return to Discover.
6. Show **The Wound** sponsored demo post and its `SPONSORED` label.
7. Show the first organic For You recommendation and explain the match label.
8. Scroll through New to ArtTaste and Beyond the Familiar and point out the restrained outlines.
9. Like/save an artwork and show the updated collection.
10. Open an artwork detail page and point out artist, metadata and attribution/licensing.

Do not change and save preferences during the live demo unless the resulting feed change is intentional.

## 8. Key Technical Points to Explain

- Flutter is separated into feature modules; Riverpod connects UI to repositories.
- Auth redirects are centralized in GoRouter.
- The recommendation service verifies Firebase ID tokens.
- The scorer is explainable and deterministic.
- Missing metadata is handled explicitly and cannot artificially inflate scores.
- Dislikes are excluded before ranking; likes and saves are stored but do not currently alter ranking.
- The sponsored post is an isolated demo placement, not part of organic scoring.
- Artwork images are delivered from R2 and shown with fallbacks and aspect-ratio preservation.
- Firestore rules enforce owner-only profile/interaction access.

## 9. Honest Limitations

- The app is a **local demonstration**, not a deployed product.
- Closing the laptop stops the backend/Emulators.
- The phone needs USB + ADB reverse.
- The catalog contains 132 works in the demo environment.
- The recommendation algorithm is rule-based, not learned.
- Likes and saves do not yet train the recommender.
- The identity is preference-based, not personality-based.
- Sponsored content is a demo configuration, not a real advertising system.
- Production hosting, monitoring, analytics and broader licensing validation are future work.

## 10. Closing Statement

ArtTaste demonstrates a complete local pipeline: a Flutter client, Firebase authentication and data, a FastAPI recommendation service, deterministic personalized ranking, discovery-oriented feed sections, and R2 image delivery. It is ready for a controlled classroom demonstration provided the laptop services and USB connection remain active.
