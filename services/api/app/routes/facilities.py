from typing import Literal

from fastapi import APIRouter, Depends, Query

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..services.geo import rank_by_distance
from ..services.supabase_rest import SupabaseREST

router = APIRouter(prefix="/api/v1/facilities", tags=["facilities"])

FacilityType = Literal["hospital", "clinic", "diagnostic_lab", "pharmacy"]


@router.get("")
async def search_facilities(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
    type: FacilityType | None = None,
    service: str | None = Query(None, max_length=60),
    radius_km: float = Query(5, gt=0, le=50),
    limit: int = Query(10, ge=1, le=30),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    """Curated dataset only. Never invent facilities; an empty list is a valid answer."""
    params = {
        "select": "id,name,facility_type,address,latitude,longitude,phone,services,"
        "opening_hours,last_verified_at,source_note,is_demo",
        "is_active": "eq.true",
    }
    if type:
        params["facility_type"] = f"eq.{type}"
    if service:
        params["services"] = f"cs.{{{service.strip().upper()}}}"
    rows = await SupabaseREST(settings, user.token).select("facilities", params)
    results = rank_by_distance(rows, lat, lng, radius_km, limit)
    return {"results": results, "count": len(results), "distance_note": "approximate straight-line distance"}
