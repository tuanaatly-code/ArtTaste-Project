# ArtTaste

**Personalized art discovery for museum collections.**

ArtTaste is a Flutter application that turns an explicit taste profile into a personal way through art. Users choose movements, media, colors, subjects, and historical periods; receive explainable artwork recommendations; explore artwork details and museum attribution; save a private collection; and customize a visual profile.

This repository is the final course-delivery version of the project. It is an academic demonstration rather than a commercial service.

## Current status

- Production Firebase project: `arttaste-5f8bc`
- Production catalog: **144 artworks / 49 artists / 62 paintings**
- Recommendation backend: **FastAPI on Render**
- Android package: `com.arttaste.arttaste`
- Final APK: `app/build/app/outputs/flutter-apk/app-debug.apk`
- Final report: [ARTTASTE_FINAL_PROJECT_REPORT.md](docs/ARTTASTE_FINAL_PROJECT_REPORT.md)
- PDF report: [ARTTASTE_FINAL_PROJECT_REPORT.pdf](docs/ARTTASTE_FINAL_PROJECT_REPORT.pdf)
- Word report: [ARTTASTE_FINAL_PROJECT_REPORT.docx](docs/ARTTASTE_FINAL_PROJECT_REPORT.docx)
- Release checklist: [FINAL_RELEASE_CHECKLIST.md](docs/FINAL_RELEASE_CHECKLIST.md)

## Features

- Email/password authentication with session restoration
- Six-step onboarding for movements, artwork types, colors, themes, periods, and exclusions
- Deterministic, explainable recommendations with a per-artist diversity cap
- For You, Hidden Gems, and additional discovery sections
- Artwork details with museum source, credit line, license, and image fallback
- Owner-scoped likes, dislikes, and saved artworks
- Editable preferences and featured profile works
- Five profile templates and five accent palettes
- Explicitly labelled sponsored demonstration content, separate from organic ranking
- Gallery launcher icon and adaptive Android assets

## Architecture

```text
Flutter (Riverpod + GoRouter)
  ├── Firebase Authentication
  ├── Cloud Firestore: artworks, artists, users, interactions
  ├── FastAPI recommendation service on Render
  └── Museum image sources: Met, Cleveland, Art Institute of Chicago
```

![ArtTaste architecture](docs/arttaste-architecture.svg)

The client reads the catalog and owner-scoped profile/interaction data. The backend validates Firebase ID tokens and performs recommendation scoring server-side. Catalog records are read-only to ordinary clients under the Firestore rules.

## Repository structure

```text
app/                        Flutter client and tests
services/recommendation/    FastAPI recommendation service and tests
data/                       Curated catalog, staging data, import/migration tools, data tests
firebase/                   Firestore rules and rules tests
docs/                       Reports, diagrams, and final project documentation
scripts/                    Local build and icon-generation helpers
render.yaml                 Render service configuration reference
```

## Local setup

Prerequisites:

- Flutter SDK with Android toolchain
- Python 3.11+
- Node.js (for Firestore rules tests)
- Firebase CLI authenticated locally if running production commands

The exact toolchain paths are machine-specific and intentionally not committed.

```powershell
# Flutter client
cd app
flutter pub get
flutter test
flutter analyze

# Backend
python -m venv .venv
.venv\Scripts\pip install -e "services/recommendation"

# Data tests and rules tests
python -m pytest data/tests
npm install
npm run test:rules
```

## Production build

```powershell
cd app

flutter build apk --debug `
  --dart-define=APP_ENV=production `
  --dart-define=USE_FIREBASE_EMULATOR=false `
  --dart-define=API_BASE_URL=https://arttaste-recommendation-trial.onrender.com `
  --dart-define=RECOMMENDATION_TIMEOUT_SECONDS=90
```

The production APK must not use emulator endpoints. Firebase client configuration is generated locally and is intentionally excluded from version control.

## Data and image rights

The catalog contains public-domain or openly licensed records with source, credit, and rights metadata. Image URLs remain hosted by their source institutions:

- The Metropolitan Museum of Art Open Access
- Cleveland Museum of Art CC0
- Art Institute of Chicago public-domain IIIF records

AIC images require both the normal User-Agent and `AIC-User-Agent`; the app applies the AIC-specific header only to AIC IIIF hosts. No museum image is rehosted by this application.

## Known limitations

- Abstract Art is limited to one work.
- Surrealism, Contemporary Art, Digital Art, and the Contemporary period have no suitable catalog coverage and are hidden from new selections.
- Expressionism has five works but no paintings.
- Cubism + Painting returns four matching works because of the per-artist diversity cap.
- Render free-tier cold starts can take about a minute.
- The final Phase 18 launcher-icon/navigation APK has been rebuilt but not yet installed on the physical device.

## Documentation

- [Final project report (Markdown)](docs/ARTTASTE_FINAL_PROJECT_REPORT.md)
- [Final project report (PDF)](docs/ARTTASTE_FINAL_PROJECT_REPORT.pdf)
- [Final release checklist](docs/FINAL_RELEASE_CHECKLIST.md)
- [Production readiness master report](docs/PRODUCTION_READINESS_MASTER_REPORT.md)
- [Final catalog and theme report](docs/PHASE_15_FINAL_CATALOG_AND_THEME_REPORT.md)
- [Device verification](docs/PHASE_17_FINAL_DEVICE_VERIFICATION_REPORT.md)
- [Icon and navigation fix](docs/PHASE_18_ICON_AND_PROFILE_NAVIGATION_FIX.md)

## Project context

ArtTaste was developed as a Computer Engineering undergraduate final project. The goal is a stable, understandable, visually considered course demonstration with a real cloud catalog, real museum artworks, authenticated recommendations, and honest documentation of what is and is not implemented.
