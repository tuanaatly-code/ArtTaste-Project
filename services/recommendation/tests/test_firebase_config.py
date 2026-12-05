from __future__ import annotations

import os
from types import SimpleNamespace

import pytest
from pydantic import ValidationError

from app.core import firebase as firebase_module
from app.core.config import DEMO_PROJECT_ID, Settings


@pytest.mark.parametrize("environment", ["production", "PROD", " Prod "])
def test_production_aliases_reject_preview(environment: str) -> None:
    with pytest.raises(ValidationError):
        Settings(environment=environment, enable_preview=True)


@pytest.mark.parametrize("environment", ["production", "prod"])
def test_production_aliases_reject_emulator_mode(environment: str) -> None:
    with pytest.raises(ValidationError):
        Settings(
            environment=environment,
            firebase_emulator_mode=True,
            firebase_project_id=DEMO_PROJECT_ID,
            firebase_auth_emulator_host="127.0.0.1:9099",
            firestore_emulator_host="127.0.0.1:8080",
        )


def test_preview_is_disabled_by_default() -> None:
    assert Settings().enable_preview is False


def test_development_can_enable_preview() -> None:
    assert Settings(environment="development", enable_preview=True).enable_preview


@pytest.mark.parametrize("environment", ["development", "test"])
def test_emulator_mode_requires_demo_project_and_hosts(environment: str) -> None:
    settings = Settings(
        environment=environment,
        firebase_emulator_mode=True,
        firebase_project_id=DEMO_PROJECT_ID,
        firebase_auth_emulator_host="127.0.0.1:9099",
        firestore_emulator_host="127.0.0.1:8080",
    )
    assert settings.firebase_emulator_mode is True

    with pytest.raises(ValidationError):
        Settings(
            environment=environment,
            firebase_emulator_mode=True,
            firebase_project_id="other-project",
            firebase_auth_emulator_host="127.0.0.1:9099",
            firestore_emulator_host="127.0.0.1:8080",
        )

    with pytest.raises(ValidationError):
        Settings(
            environment=environment,
            firebase_emulator_mode=True,
            firebase_project_id=DEMO_PROJECT_ID,
        )


@pytest.mark.parametrize(
    "host",
    ["example.com:9099", "10.0.0.5:8080", "127.0.0.1", "127.0.0.1:notaport"],
)
def test_emulator_mode_rejects_non_loopback_or_malformed_hosts(host: str) -> None:
    with pytest.raises(ValidationError):
        Settings(
            environment="test",
            firebase_emulator_mode=True,
            firebase_project_id=DEMO_PROJECT_ID,
            firebase_auth_emulator_host=host,
            firestore_emulator_host="127.0.0.1:8080",
        )


def _fake_app():
    return SimpleNamespace(project_id=DEMO_PROJECT_ID)


def test_emulator_initialization_uses_anonymous_credentials_and_hosts(
    monkeypatch,
) -> None:
    settings = Settings(
        environment="test",
        firebase_emulator_mode=True,
        firebase_project_id=DEMO_PROJECT_ID,
        firebase_auth_emulator_host="127.0.0.1:9099",
        firestore_emulator_host="127.0.0.1:8080",
    )
    anon = object()
    captured: dict[str, object] = {}

    def fake_initialize(credential, options):
        captured["credential"] = credential
        captured["options"] = options
        captured["auth_host"] = os.environ.get("FIREBASE_AUTH_EMULATOR_HOST")
        captured["firestore_host"] = os.environ.get("FIRESTORE_EMULATOR_HOST")
        return _fake_app()

    monkeypatch.setattr(firebase_module.firebase_admin, "initialize_app", fake_initialize)
    monkeypatch.setattr(
        firebase_module.credentials,
        "ApplicationDefault",
        lambda: (_ for _ in ()).throw(AssertionError("ADC must not be used")),
    )
    monkeypatch.setattr(firebase_module, "get_settings", lambda: settings)
    monkeypatch.setattr(firebase_module, "AnonymousCredentials", lambda: anon)
    monkeypatch.setattr(firebase_module.firebase_admin, "_apps", {})
    monkeypatch.delenv("FIREBASE_AUTH_EMULATOR_HOST", raising=False)
    monkeypatch.delenv("FIRESTORE_EMULATOR_HOST", raising=False)
    firebase_module.get_firebase_app.cache_clear()
    try:
        app = firebase_module.get_firebase_app()
    finally:
        firebase_module.get_firebase_app.cache_clear()
        monkeypatch.delenv("FIREBASE_AUTH_EMULATOR_HOST", raising=False)
        monkeypatch.delenv("FIRESTORE_EMULATOR_HOST", raising=False)

    assert app.project_id == DEMO_PROJECT_ID
    assert captured["credential"] is anon
    assert captured["options"] == {"projectId": DEMO_PROJECT_ID}
    assert captured["auth_host"] == "127.0.0.1:9099"
    assert captured["firestore_host"] == "127.0.0.1:8080"


def test_production_initialization_uses_adc(monkeypatch) -> None:
    settings = Settings(
        environment="production",
        firebase_project_id="production-project",
    )
    adc = object()
    captured: dict[str, object] = {}

    def fake_initialize(credential, options):
        captured["credential"] = credential
        return SimpleNamespace(project_id="production-project")

    monkeypatch.setattr(firebase_module.credentials, "ApplicationDefault", lambda: adc)
    monkeypatch.setattr(firebase_module.firebase_admin, "initialize_app", fake_initialize)
    monkeypatch.setattr(firebase_module.firebase_admin, "_apps", {})
    monkeypatch.setattr(firebase_module, "get_settings", lambda: settings)
    monkeypatch.delenv("FIREBASE_AUTH_EMULATOR_HOST", raising=False)
    monkeypatch.delenv("FIRESTORE_EMULATOR_HOST", raising=False)
    firebase_module.get_firebase_app.cache_clear()
    try:
        app = firebase_module.get_firebase_app()
    finally:
        firebase_module.get_firebase_app.cache_clear()

    assert app.project_id == "production-project"
    assert captured["credential"] is adc


def test_production_initialization_accepts_environment_service_account(
    monkeypatch,
) -> None:
    settings = Settings(
        environment="production",
        firebase_project_id="production-project",
    )
    certificate = object()
    captured: dict[str, object] = {}

    def fake_initialize(credential, options):
        captured["credential"] = credential
        return SimpleNamespace(project_id="production-project")

    monkeypatch.setenv(
        "FIREBASE_SERVICE_ACCOUNT_JSON",
        '{"type":"service_account","project_id":"production-project"}',
    )
    monkeypatch.setattr(
        firebase_module.credentials,
        "Certificate",
        lambda payload: certificate,
    )
    monkeypatch.setattr(firebase_module.firebase_admin, "initialize_app", fake_initialize)
    monkeypatch.setattr(firebase_module.firebase_admin, "_apps", {})
    monkeypatch.setattr(firebase_module, "get_settings", lambda: settings)
    monkeypatch.delenv("FIREBASE_AUTH_EMULATOR_HOST", raising=False)
    monkeypatch.delenv("FIRESTORE_EMULATOR_HOST", raising=False)
    firebase_module.get_firebase_app.cache_clear()
    try:
        app = firebase_module.get_firebase_app()
    finally:
        firebase_module.get_firebase_app.cache_clear()

    assert app.project_id == "production-project"
    assert captured["credential"] is certificate
