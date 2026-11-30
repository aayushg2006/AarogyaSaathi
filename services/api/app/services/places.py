"""Real nearby labs / hospitals / clinics / pharmacies from OpenStreetMap (Nominatim).

Overpass was too slow/unreliable during testing, so we use Nominatim's bounded
keyword search around the user's point. Usage policy: <= 1 request/second, a
User-Agent, and caching — all handled here. Results only say what is *listed*
on OpenStreetMap: never availability, timings we did not verify, prices or slots.
Never logs coordinates.
"""

import asyncio
import time
from typing import Literal

import httpx

from .geo import haversine_km
from .supabase_rest import shared_client

NOMINATIM = "https://nominatim.openstreetmap.org"
# Fallback with the same OpenStreetMap data. Nominatim blocks many shared cloud IPs
# (e.g. Render), so the hosted API usually ends up here.
PHOTON = "https://photon.komoot.io"
NOMINATIM_RETRY_SECONDS = 600
USER_AGENT = "health-journey-demo/1.0 (hackathon prototype)"
Kind = Literal["lab", "hospital", "clinic", "pharmacy"]

KEYWORDS: dict[str, list[str]] = {
    "lab": ["diagnostic", "laboratory", "pathology"],
    "hospital": ["hospital"],
    "clinic": ["clinic"],
    "pharmacy": ["pharmacy", "chemist"],
}
LAB_WORDS = ("diagnos", "lab", "patholog", "imaging", "scan")
CACHE_SECONDS = 600

_lock = asyncio.Lock()
_last_call = 0.0
_cache: dict[tuple, tuple[float, list[dict]]] = {}
_nominatim_down_until = 0.0


class PlacesError(Exception):
    pass


async def _nominatim(path: str, params: dict) -> list[dict]:
    """One polite request: serialised, >= 1.1 s apart."""
    global _last_call
    async with _lock:
        wait = 1.1 - (time.monotonic() - _last_call)
        if wait > 0:
            await asyncio.sleep(wait)
        try:
            resp = await shared_client().get(
                f"{NOMINATIM}/{path}",
                params={"format": "jsonv2", **params},
                headers={"User-Agent": USER_AGENT, "Accept-Language": "en"},
                timeout=12,
            )
        except httpx.HTTPError as exc:
            raise PlacesError(f"nominatim unreachable: {type(exc).__name__}") from exc
        finally:
            _last_call = time.monotonic()
    if resp.status_code != 200:
        raise PlacesError(f"nominatim http {resp.status_code}")
    data = resp.json()
    return data if isinstance(data, list) else [data]


async def _photon(path: str, params: dict) -> list[dict]:
    """Photon (komoot) -> items shaped like Nominatim results."""
    try:
        resp = await shared_client().get(
            f"{PHOTON}/{path}", params=params, headers={"User-Agent": USER_AGENT}, timeout=12
        )
    except httpx.HTTPError as exc:
        raise PlacesError(f"photon unreachable: {type(exc).__name__}") from exc
    if resp.status_code != 200:
        raise PlacesError(f"photon http {resp.status_code}")
    items = []
    for f in resp.json().get("features", []):
        pr = f.get("properties") or {}
        lng, lat = (f.get("geometry") or {}).get("coordinates", [None, None])
        if lat is None:
            continue
        parts = [pr.get(k) for k in ("name", "street", "locality", "district", "city", "state") if pr.get(k)]
        items.append(
            {
                "osm_type": pr.get("osm_type"),
                "osm_id": pr.get("osm_id"),
                "name": pr.get("name"),
                "type": pr.get("osm_value"),
                "lat": lat,
                "lon": lng,
                "display_name": ", ".join(dict.fromkeys(parts)),
                "extratags": {},
                "address": {"suburb": pr.get("district") or pr.get("locality"), "city": pr.get("city")},
            }
        )
    return items


async def _search_items(word: str, lat: float, lng: float, d: float) -> list[dict]:
    """Nominatim first; Photon if Nominatim is failing (remembered for 10 minutes)."""
    global _nominatim_down_until
    if time.monotonic() >= _nominatim_down_until:
        try:
            return await _nominatim(
                "search",
                {
                    "q": word,
                    "countrycodes": "in",
                    "viewbox": f"{lng - d},{lat + d},{lng + d},{lat - d}",
                    "bounded": 1,
                    "limit": 25,
                    "extratags": 1,
                },
            )
        except PlacesError:
            _nominatim_down_until = time.monotonic() + NOMINATIM_RETRY_SECONDS
    return await _photon(
        "api/", {"q": word, "lat": lat, "lon": lng, "limit": 25, "bbox": f"{lng - d},{lat - d},{lng + d},{lat + d}"}
    )


def _kind_of(item: dict, wanted: str) -> str:
    name = (item.get("name") or "").lower()
    t = item.get("type") or ""
    if any(w in name for w in LAB_WORDS) or t == "laboratory":
        return "lab"
    if t in {"pharmacy", "chemist"}:
        return "pharmacy"
    if t == "hospital":
        return "hospital"
    if t in {"clinic", "doctors"}:
        return "clinic"
    return wanted


def _address(display_name: str, name: str) -> str:
    parts = [p.strip() for p in display_name.split(",")]
    if parts and parts[0] == name:
        parts = parts[1:]
    return ", ".join(parts[:4])


async def search(lat: float, lng: float, kind: Kind, radius_km: float = 5, limit: int = 15) -> list[dict]:
    key = (kind, round(lat, 2), round(lng, 2), radius_km)
    hit = _cache.get(key)
    if hit and time.monotonic() - hit[0] < CACHE_SECONDS:
        return hit[1][:limit]

    d = radius_km / 111.0
    seen: set[str] = set()
    results: list[dict] = []
    for word in KEYWORDS[kind]:
        items = await _search_items(word, lat, lng, d)
        for it in items:
            osm_id = f"{it.get('osm_type')}/{it.get('osm_id')}"
            name = (it.get("name") or "").strip()
            if osm_id in seen or not name:
                continue
            seen.add(osm_id)
            tags = it.get("extratags") or {}
            plat, plng = float(it["lat"]), float(it["lon"])
            results.append(
                {
                    "id": f"osm:{osm_id}",
                    "name": name,
                    "kind": _kind_of(it, kind),
                    "latitude": plat,
                    "longitude": plng,
                    "distance_km": round(haversine_km(lat, lng, plat, plng), 1),
                    "address": _address(it.get("display_name") or "", name),
                    "phone": tags.get("phone") or tags.get("contact:phone"),
                    "website": tags.get("website") or tags.get("contact:website"),
                    "opening_hours_listed": tags.get("opening_hours"),
                    "source": "openstreetmap",
                    "is_demo": False,
                }
            )
    if kind == "lab":  # keep real labs first; hospitals with labs are still useful
        results.sort(key=lambda r: (r["kind"] != "lab", r["distance_km"]))
    else:
        results.sort(key=lambda r: r["distance_km"])
    results = [r for r in results if r["distance_km"] <= radius_km * 1.5]
    _cache[key] = (time.monotonic(), results)
    return results[:limit]


async def geocode(q: str) -> list[dict]:
    try:
        items = await _nominatim("search", {"q": q, "countrycodes": "in", "limit": 5, "addressdetails": 0})
    except PlacesError:
        items = await _photon("api/", {"q": f"{q}, India", "limit": 5})
    return [
        {"label": it.get("display_name", "")[:120], "latitude": float(it["lat"]), "longitude": float(it["lon"])}
        for it in items
        if it.get("lat") and it.get("lon")
    ]


async def reverse_city(lat: float, lng: float) -> str | None:
    """City/area name for a point (to show "near Kandivali"); never stored precisely."""
    try:
        items = await _nominatim("reverse", {"lat": lat, "lon": lng, "zoom": 14, "addressdetails": 1})
    except PlacesError:
        items = await _photon("reverse", {"lat": lat, "lon": lng})
    addr = (items[0] if items else {}).get("address") or {}
    return (
        addr.get("suburb") or addr.get("city_district") or addr.get("city") or addr.get("town") or addr.get("village")
    )
