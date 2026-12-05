from fastapi import FastAPI

from app.api.recommendations import router as recommendations_router
from app.core.config import get_settings

settings = get_settings()

app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="Personalized recommendation service for ArtTaste.",
)

app.include_router(recommendations_router)


@app.get("/health", tags=["system"])
def health() -> dict[str, str]:
    """Liveness endpoint used by local checks and Cloud Run."""
    return {
        "status": "ok",
        "service": "arttaste-recommendation",
        "environment": settings.environment,
    }
