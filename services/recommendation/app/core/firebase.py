"""Firebase Admin initialization and authenticated identity helpers."""

from __future__ import annotations

import json
import logging
import os
from functools import lru_cache

import firebase_admin
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from firebase_admin import auth, credentials, firestore
from google.api_core.exceptions import GoogleAPICallError, RetryError
from google.auth.exceptions import DefaultCredentialsError, TransportError
from google.auth.credentials import AnonymousCredentials

from app.core.config import DEMO_PROJECT_ID, get_settings

logger = logging.getLogger(__name__)
bearer_scheme = HTTPBearer(auto_error=False)


class FirebaseConfigurationError(RuntimeError):
    """Raised when backend Firebase configuration is missing or invalid."""


def _application_credentials():
    """Load ADC or a service-account JSON supplied through the environment.

    The JSON environment variable is intended for hosts where mounting a
    credential file is inconvenient. It is never logged or returned.
    """
    raw = os.environ.get("FIREBASE_SERVICE_ACCOUNT_JSON")
    if not raw:
        return credentials.ApplicationDefault()
    try:
        payload = json.loads(raw)
        if not isinstance(payload, dict):
            raise ValueError("service account JSON must be an object")
        return credentials.Certificate(payload)
    except (TypeError, ValueError, json.JSONDecodeError) as exc:
        raise FirebaseConfigurationError(
            "FIREBASE_SERVICE_ACCOUNT_JSON is not a valid service account"
        ) from exc


@lru_cache
def get_firebase_app():
    settings = get_settings()
    if not settings.firebase_project_id:
        raise FirebaseConfigurationError(
            "ARTTASTE_FIREBASE_PROJECT_ID is not configured"
        )

    if settings.firebase_emulator_mode:
        if settings.firebase_project_id != DEMO_PROJECT_ID:
            raise FirebaseConfigurationError(
                f"Emulator mode requires project {DEMO_PROJECT_ID}"
            )
        if not settings.firebase_auth_emulator_host:
            raise FirebaseConfigurationError(
                "ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST is not configured"
            )
        if not settings.firestore_emulator_host:
            raise FirebaseConfigurationError(
                "ARTTASTE_FIRESTORE_EMULATOR_HOST is not configured"
            )
        if firebase_admin._apps:
            raise FirebaseConfigurationError(
                "Emulator mode requires a fresh Firebase Admin app"
            )
        # Admin SDK Auth and Firestore use these emulator hosts. Anonymous
        # credentials are explicit; this path never consults ADC.
        os.environ["FIREBASE_AUTH_EMULATOR_HOST"] = (
            settings.firebase_auth_emulator_host
        )
        os.environ["FIRESTORE_EMULATOR_HOST"] = settings.firestore_emulator_host
        try:
            app = firebase_admin.initialize_app(
                AnonymousCredentials(),
                options={"projectId": DEMO_PROJECT_ID},
            )
        except (DefaultCredentialsError, ValueError) as exc:
            raise FirebaseConfigurationError(
                "Firebase Emulator Admin initialization failed"
            ) from exc
    else:
        if os.environ.get("FIREBASE_AUTH_EMULATOR_HOST") or os.environ.get(
            "FIRESTORE_EMULATOR_HOST"
        ):
            raise FirebaseConfigurationError(
                "Emulator hosts are set without ARTTASTE_FIREBASE_EMULATOR_MODE"
            )
        if firebase_admin._apps:
            app = firebase_admin.get_app()
        else:
            try:
                app = firebase_admin.initialize_app(
                    _application_credentials(),
                    options={"projectId": settings.firebase_project_id},
                )
            except (DefaultCredentialsError, ValueError) as exc:
                raise FirebaseConfigurationError(
                    "Firebase Admin credentials are not configured"
                ) from exc

    if app.project_id != settings.firebase_project_id:
        raise FirebaseConfigurationError("Firebase Admin project does not match settings")
    return app


@lru_cache
def get_firestore_client():
    return firestore.client(app=get_firebase_app())


def verify_firebase_token(token: str) -> dict:
    return auth.verify_id_token(
        token,
        app=get_firebase_app(),
        check_revoked=True,
    )


def get_authenticated_uid(
    credentials_header: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
) -> str:
    """Resolve the UID from a verified Firebase token, never from client data."""
    if credentials_header is None or credentials_header.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="A Firebase bearer token is required",
        )

    try:
        payload = verify_firebase_token(credentials_header.credentials)
    except (auth.InvalidIdTokenError, auth.UserDisabledError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Firebase ID token",
        ) from exc
    except (
        FirebaseConfigurationError,
        DefaultCredentialsError,
        auth.CertificateFetchError,
        GoogleAPICallError,
        RetryError,
        TransportError,
        OSError,
    ) as exc:
        logger.exception("Firebase authentication infrastructure failed")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Authentication is temporarily unavailable",
        ) from exc

    uid = payload.get("uid")
    if not isinstance(uid, str) or not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Verified token has no UID",
        )
    return uid
