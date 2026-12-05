# Phase 8 — Repository Audit (Pre-Publication)

**Date:** 5 December 2026  
**Source:** local ArtTaste working tree  
**Purpose:** decide what is safe and necessary to publish before creating the new GitHub repository

---

## 1. Git State Found

- Branch: `main`
- HEAD: `04b12f3`
- Commits in existing history: 25
- Existing remote: `https://github.com/tuanaatly-code/arttaste.git` (old repository; not to be pushed)
- Tracked files: 257
- The working tree contains many uncommitted and untracked Phase 4–7 files. These are the source of truth for publication.
- The old repository is not being reused, force-pushed, or rewritten.

---

## 2. Original Top-Level Structure

```text
arttaste/
├── app/                 Flutter application (large local build/tool state)
├── data/                Curated data, pilots, reports, importer scripts, venv, raw downloads
├── docs/                Architecture, phase reports, project reports
├── firebase/            Rules, indexes, emulator config/data, tests, debug logs
├── services/            FastAPI recommendation service, venv, tests
├── scripts/             Local toolchain helpers and presentation scripts
├── tools/               Downloaded Flutter/Android SDKs and local caches
├── node_modules/        Firebase CLI and rules-test dependencies
├── package.json         Firebase rules-test tooling
├── package-lock.json
├── README.md
├── PROJECT_OVERVIEW.md
├── render.yaml
├── .gitignore
├── .gitattributes
├── .editorconfig
├── .npmrc
└── local logs / pip temp directories
```

Large local state:

| Directory | Approx. size | Decision |
|---|---:|---|
| `tools/` | 15.6 GB | Exclude — local Flutter/Android SDKs |
| `data/` | 775 MB | Include selected source only; exclude `.venv`, `raw/`, caches |
| `node_modules/` | 373 MB | Exclude — install from `package-lock.json` |
| `services/` | 95 MB | Include source/tests; exclude `.venv`, egg-info, cache |
| `app/` | 3.9 GB | Include source; exclude `.dart_tool`, `build`, IDE state |
| `.git/` | 1.6 MB | New repository gets a fresh history |

---

## 3. Publication Structure

The actual architecture is preserved; the backend stays under `services/recommendation` because renaming it would break imports and commands.

```text
ArtTaste-Project/
├── app/                         # Flutter app: lib, test, assets, Android/iOS source
├── services/recommendation/     # FastAPI backend: app, tests, pyproject, env example
├── data/                        # curated datasets, pilots, reports, scripts, tests
├── firebase/                    # Firestore rules, indexes, emulator config, rules tests
├── docs/                        # architecture, phase reports, audit/publication reports
├── scripts/                     # selected portable development scripts only
├── package.json                 # rules-test tooling
├── package-lock.json
├── render.yaml                  # optional deployment template; not deployed
├── .gitignore
├── .gitattributes
├── .editorconfig
└── README.md
```

`services/recommendation` is retained deliberately instead of moving it to `backend/`.

---

## 4. Files Included

Source and reproducibility:

- `app/lib/`, `app/test/`, `app/assets/`
- `app/pubspec.yaml`, `app/pubspec.lock`, `app/analysis_options.yaml`
- Android and iOS source/configuration needed to build, excluding generated/local files
- `app/README.md`
- `services/recommendation/app/`, `services/recommendation/tests/`
- `services/recommendation/pyproject.toml`, `README.md`, `.env.example`
- `data/curated/`, `data/pilots/`, `data/reports/`
- `data/scripts/` and `data/tests/`
- `firebase/firestore.rules`, `firestore.indexes.json`, `firebase.json`
- `firebase/tests/`, `firebase/README.md`, `.firebaserc.example`
- `docs/` reports and architecture notes (excluding redundant generated PDF)
- `package.json`, `package-lock.json` for Firebase rules tests
- `render.yaml` as a non-active reference configuration
- New root `README.md`, `.gitignore`, `.gitattributes`, `.editorconfig`
- This audit and the final publication report

Android/iOS build files:

- Gradle wrapper files, Gradle scripts, Android manifest/resources
- iOS Xcode project, Runner sources/Info.plist/assets, Podfile and Podfile.lock
- App icons and branding assets

---

## 5. Files Excluded From Git

### Credentials / local Firebase configuration

- `app/lib/firebase_options.dart`
- `app/firebase.json`
- `app/android/app/google-services.json`
- `app/ios/Runner/GoogleService-Info.plist`
- `app/android/local.properties`
- `app/android/key.properties`, keystores/signing keys
- `.env` files; only `.env.example` placeholders are published
- `.npmrc` (local cache path)

These are excluded because they are local Firebase/client project configuration or machine-specific paths. README will instruct `flutterfire configure` locally.

### User/emulator data

- `firebase/emulator-data/`
- local logs, test credentials, any temporary interaction/user data
- `tools/tmp/`

### Generated/cache/build state

- `.dart_tool/`, `build/`, `.gradle/`, `.idea/`, `*.iml`
- `.venv/`, `__pycache__/`, `.pytest_cache/`, egg-info
- `node_modules/`
- `pip-*` temporary directories
- generated iOS Flutter config (`Generated.xcconfig`, `flutter_export_environment.sh`, `ephemeral/`)
- `app/ios/Pods/`, `.symlinks/`
- APK/AAB, coverage, logs
- PDF generation output (the Markdown report remains)

### Local-only helpers

- `present.cmd` / `present.ps1` / `save-demo.ps1` / `save-demo.cmd`
- `scripts/dev.ps1` / `dev.cmd` (reference the excluded local `tools/` SDK)
- `scripts/build-remote.ps1` (deployment helper; not used in this phase)
- `scripts/check.ps1` / `check.cmd` (reference local venvs/toolchain)
- `scripts/generate_app_icon.py` (local generation helper; icon assets are included)

---

## 6. Security Audit Findings

### Current files

- No private keys found.
- No Firebase service-account JSON found.
- No R2 access/secret key values found; only environment-variable names and placeholder documentation.
- No GitHub/openai/AWS token patterns found.
- Firebase client API keys are present only in local excluded config:
  - `app/lib/firebase_options.dart`
  - `app/ios/Runner/GoogleService-Info.plist`
- The source repository will not contain those files.
- `.npmrc` contains only cache/fund/audit settings, but is excluded because its cache path is local.
- R2 upload scripts use environment variables; no secret values are present.
- `render.yaml` uses `sync: false` for project/service-account values; no secret is present.
- Documentation contains local absolute paths in one historical test report; the publication copy will sanitize those to `<repo>`.
- No test-account credentials or personal email were found in source/test files outside local ignored artifacts.

### Git history

- 25 commits checked.
- No private-key, service-account, GitHub token, OpenAI-style token, AWS key, or real R2 credential value found in history.
- One historical `data/scripts/README.md` line mentions `R2_SECRET_ACCESS_KEY`; it is a placeholder and was verified as such.
- Historical `.npmrc` versions contain only `cache`, `fund`, and `audit` keys.
- Historical `.env.example` versions contain only configuration names and placeholders.
- The existing history is not being published. The new repository will start with one clean initial commit.

### Author identity

The old Git config uses a personal email address. The new publication repository will use the GitHub noreply identity locally, so the initial commit does not expose a personal email.

---

## 7. Git History and Old Remote

- Old repo: `tuanaatly-code/arttaste`
- New repo will be a separate repository with a fresh initial commit.
- No history rewrite, force-push, reset, clean, stash, or deletion of the old repo.

---

## 8. Publication Decision

**Safe to publish publicly after the exclusions above.**

The repository will contain no actual secret, service-account credential, emulator user database, local machine path, APK, or generated cache. Firebase client configuration is omitted and documented as a required local setup step.
