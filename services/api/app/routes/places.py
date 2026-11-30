"""Find real places near the user (OpenStreetMap) plus our curated DEMO facilities.

Public data only, so no sign-in is required (works in keyless demo mode too).
Coordinates are used for this request and never stored or logged.
"""

from typing import Literal

from fastapi import APIRouter, HTTPException, Query

from ..services import places

router = APIRouter(prefix="/api/v1/places", tags=["places"])

NOTE = "Listed on OpenStreetMap. Services, timings and prices are not verified — please call the centre before going."


@router.get("/search")
async def search(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    kind: Literal["lab", "hospital", "clinic", "pharmacy"] = "lab",
    radius_km: float = Query(5, gt=0, le=25),
    limit: int = Query(40, ge=1, le=60),
) -> dict:
    try:
        results = await places.search(lat, lng, kind, radius_km, limit)
    except places.PlacesError as exc:
        raise HTTPException(503, detail="places_unavailable") from exc
    return {
        "results": results,
        "count": len(results),
        "provider": places.status["provider"],
        "note": NOTE,
        "attribution": "© OpenStreetMap contributors",
    }


@router.get("/geocode")
async def geocode(q: str = Query(..., min_length=2, max_length=100)) -> dict:
    try:
        return {"results": await places.geocode(q)}
    except places.PlacesError as exc:
        raise HTTPException(503, detail="places_unavailable") from exc


@router.get("/reverse")
async def reverse(lat: float = Query(..., ge=-90, le=90), lng: float = Query(..., ge=-180, le=180)) -> dict:
    try:
        return {"area": await places.reverse_city(lat, lng)}
    except places.PlacesError as exc:
        raise HTTPException(503, detail="places_unavailable") from exc
