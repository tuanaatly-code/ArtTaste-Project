# Recommendation service

FastAPI service for ArtTaste personalized recommendations.

## Status

Phase 5.3: authenticated `GET /v1/recommendations`, Firebase ID-token
verification, Firestore profile/catalog/interaction repositories, and the
development-only `POST /v1/recommendations/preview` route. `GET /health` remains
available. No production deployment is performed by this repository checkout.

## Local development

```powershell
cd services\recommendation
python -m venv .venv
$env:UV_CACHE_DIR = "..\..\tools\uv-cache"
uv pip install --python ".venv\Scripts\python.exe" -e ".[dev]"
.\.venv\Scripts\python.exe -m pytest
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --port 8000
```

Open `http://127.0.0.1:8000/docs` for the generated API documentation.

## Authenticated recommendations

```http
GET /v1/recommendations?limit=20
Authorization: Bearer <firebase-id-token>
```

The service verifies the token with Firebase Admin, derives the UID from the
verified token only, loads `users/{uid}` and `users/{uid}/interactions` from
Firestore, reads the artwork catalog, and runs the pure scorer. Missing
profiles use cold-start preferences; Firebase configuration failures fail
closed.

Set `ARTTASTE_FIREBASE_PROJECT_ID` and provide backend-only credentials through
`GOOGLE_APPLICATION_CREDENTIALS` locally, or the attached Cloud Run service
account in deployment. Never put credentials in Flutter or Git.

## Local Firebase Emulator mode

Emulator mode is explicit and development/test-only:

```text
ARTTASTE_ENVIRONMENT=test
ARTTASTE_FIREBASE_PROJECT_ID=demo-arttaste
ARTTASTE_FIREBASE_EMULATOR_MODE=true
ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
ARTTASTE_FIRESTORE_EMULATOR_HOST=127.0.0.1:8080
```

The backend rejects Emulator mode unless the environment is `development` or
`test`, the project is exactly `demo-arttaste`, and both hosts are explicit
loopback endpoints. It uses `AnonymousCredentials`; it never falls back to ADC
in this mode. Production aliases `production` and `prod` reject Emulator mode
and preview.

Auth Emulator token verification uses the SDK's emulated-token path. The SDK
still runs `check_revoked` through the Auth Emulator user record; this is useful
for local behavior but does not reproduce production revocation infrastructure.

The development-only preview is disabled by default. Enable it explicitly
with `ARTTASTE_ENABLE_PREVIEW=true` for local development/tests. Production
configuration rejects enabling it.

## Content recommendation preview

The pure scorer lives in `app/domain/scoring.py` and is independent of FastAPI
and Firebase. The preview route is:

```http
POST /v1/recommendations/preview
```

It accepts explicit preferences and exclusions, loads the canonical
`data/curated/artworks.json` server-side, and returns ranked artwork IDs,
scores, matched categories, and evidence-based explanations. It does not use
authentication, Firestore, interactions, or external AI services.

## Configuration

Copy `.env.example` to `.env` for local values. Never commit `.env`.

Firebase Admin credentials are required for authenticated recommendations:

- Locally: `GOOGLE_APPLICATION_CREDENTIALS` pointing to a service-account JSON file outside git.
- On Cloud Run: the attached service account through Application Default Credentials.
