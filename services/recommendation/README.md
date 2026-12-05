# Recommendation service

FastAPI service for ArtTaste personalized recommendations. See the
[repository README](../README.md) for the complete project setup.

## Current behavior

- Authenticated `GET /v1/recommendations?limit=20`
- Firebase ID-token verification
- Profile, catalog, and interaction repositories
- Explicit-preference scoring with selected-artwork-type priority
- Excluded-type filtering
- Disliked-artwork filtering
- Secondary liked-artwork similarity (same media plus shared theme/movement)
- Deterministic cold-start fallback
- Development-only `POST /v1/recommendations/preview`
- `GET /health`

The service does not contain an ML model, external AI dependency, upload
endpoint, or deployment automation.

## Local setup

```powershell
cd services/recommendation
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -e ".[dev]"
Copy-Item .env.example .env
```

## Emulator mode

Set the values in `.env`:

```text
ARTTASTE_ENVIRONMENT=development
ARTTASTE_FIREBASE_PROJECT_ID=demo-arttaste
ARTTASTE_FIREBASE_EMULATOR_MODE=true
ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
ARTTASTE_FIRESTORE_EMULATOR_HOST=127.0.0.1:8080
```

Run:

```powershell
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --port 8000
```

For non-emulator development, provide Firebase Admin credentials through an
external `GOOGLE_APPLICATION_CREDENTIALS` file. Never commit service-account
JSON or R2 secrets.

## Test

```powershell
.\.venv\Scripts\python.exe -m pytest -q
```

The current verified backend baseline is **72 passed**.

## Security

- Emulator mode is explicit and only accepts the `demo-arttaste` project and
  loopback emulator hosts.
- Production mode fails closed when Firebase credentials are missing.
- Preview mode is disabled by default and rejected in production.
- No credentials are stored in this repository.
