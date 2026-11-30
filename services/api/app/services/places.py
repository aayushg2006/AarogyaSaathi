"""Real nearby labs / hospitals / clinics / pharmacies from OpenStreetMap.

1. Photon reverse search by OSM tag (amenity=hospital, healthcare=laboratory, ...)
   returns every tagged place nearest-first, plus keyword searches ("diagnostic",
   "pathology") for labs that are only tagged as clinics.
2. The OSM API adds contact tags (phone, website, opening hours) in batched calls.
3. Nominatim keyword search is the fallback if Photon is down.
Overpass was too slow/unreliable during testing. Usage policies: a User-Agent,
<= 1 request/second to Nominatim, and caching — all handled here. Results only say
what is *listed* on OpenStreetMap: never availability, timings we did not verify,
prices or slots. Never logs coordinates.
"""

import asyncio
import re
import time
from typing import Literal

import httpx

from .geo import haversine_km
from .supabase_rest import shared_client

NOMINATIM = "https://nominatim.openstreetmap.org"
# Same OpenStreetMap data. Nominatim blocks many shared cloud IPs (e.g. Render).
PHOTON = "https://photon.komoot.io"
OSM_API = "https://api.openstreetmap.org/api/0.6"
NOMINATIM_RETRY_SECONDS = 600
USER_AGENT = "health-journey-demo/1.0 (hackathon prototype)"
Kind = Literal["lab", "hospital", "clinic", "pharmacy"]

KEYWORDS: dict[str, list[str]] = {
    "lab": ["diagnostic", "laboratory", "pathology"],
    "hospital": ["hospital"],
    "clinic": ["clinic"],
    "pharmacy": ["pharmacy", "chemist"],
}
LAB_NAME = re.compile(
    r"diagnos|patholog|imaging|radiolog|pathlab|\bscans?\b|x-?ray|\bmri\b|\blab(s|oratory|oratories)?\b", re.I
)
# OSM tags Photon filters on, per kind. Labs also pull clinics/hospitals and keep the
# ones whose name says lab/diagnostic (many Indian labs are tagged as clinics).
TAGS: dict[str, list[str]] = {
    "lab": [
        "healthcare:laboratory",
        "healthcare:sample_collection",
        "amenity:clinic",
        "amenity:hospital",
        "amenity:doctors",
        "healthcare:clinic",
        "healthcare:centre",
    ],
    "hospital": ["amenity:hospital", "healthcare:hospital"],
    "clinic": [
        "amenity:clinic",
        "amenity:doctors",
        "healthcare:clinic",
        "healthcare:doctor",
        "healthcare:centre",
        "amenity:dentist",
    ],
    "pharmacy": ["amenity:pharmacy", "healthcare:pharmacy", "shop:chemist", "shop:medical_supply"],
}
PHOTON_WORDS: dict[str, list[str]] = {
    "lab": ["diagnostic", "pathology", "laboratory", "lab"],
    "hospital": ["hospital"],
    "clinic": [],
    "pharmacy": ["medical store", "chemist", "pharmacy"],
}
CACHE_SECONDS = 600
MAX_RESULTS = 60

_lock = asyncio.Lock()
_last_call = 0.0
_cache: dict[tuple, tuple[float, list[dict]]] = {}
_nominatim_down_until = 0.0
# Which source answered the last search (no coordinates) — returned by the route for diagnosis.
status: dict[str, str] = {"provider": ""}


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


async def _photon_get(path: str, params) -> list[dict]:
    """One Photon call; retried once on rate limiting / server errors / timeouts."""
    for attempt in range(2):
        try:
            resp = await shared_client().get(
                f"{PHOTON}/{path}", params=params, headers={"User-Agent": USER_AGENT}, timeout=20
            )
        except httpx.HTTPError as exc:
            if attempt == 0:
                continue
            raise PlacesError(f"photon unreachable: {type(exc).__name__}") from exc
        if resp.status_code == 200:
            return _photon_items(resp.json())
        if attempt == 0 and (resp.status_code == 429 or resp.status_code >= 500):
            await asyncio.sleep(1.5)
            continue
        raise PlacesError(f"photon http {resp.status_code}")
    raise PlacesError("photon failed")


async def _photon(path: str, params: dict) -> list[dict]:
    """Photon (komoot) -> items shaped like Nominatim results."""
    return await _photon_get(path, params)


def _photon_items(data: dict) -> list[dict]:
    items = []
    for f in data.get("features", []):
        pr = f.get("properties") or {}
        lng, lat = (f.get("geometry") or {}).get("coordinates", [None, None])
        if lat is None:
            continue
        parts = [pr.get(k) for k in ("name", "housenumber", "street", "locality", "district", "city") if pr.get(k)]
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


async def _photon_all(kind: str, lat: float, lng: float, radius_km: float) -> list[dict]:
    """Every tagged place nearest-first (Photon caps a call at 50) + keyword hits in the box."""
    d = radius_km / 111.0
    bbox = f"{lng - d},{lat - d},{lng + d},{lat + d}"
    tagged = [("lat", lat), ("lon", lng), ("radius", radius_km), ("limit", 50)]
    tagged += [("osm_tag", t) for t in TAGS[kind]]
    calls = [("reverse", tagged)] + [
        ("api/", {"q": w, "lat": lat, "lon": lng, "limit": 50, "bbox": bbox}) for w in PHOTON_WORDS[kind]
    ]
    # One at a time: the public Photon server rate-limits parallel calls from shared cloud IPs.
    items: list[dict] = []
    errors: list[str] = []
    for i, (path, params) in enumerate(calls):
        if i:
            await asyncio.sleep(0.3)
        try:
            items += await _photon_get(path, params)
        except PlacesError as exc:
            errors.append(str(exc))
    if not items and errors:
        raise PlacesError(errors[0])
    status["provider"] = "photon" + (f" (partial: {errors[0]})" if errors else "")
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


async def _nominatim_all(kind: str, lat: float, lng: float, radius_km: float) -> list[dict]:
    d = radius_km / 111.0
    items: list[dict] = []
    for word in KEYWORDS[kind]:
        items += await _search_items(word, lat, lng, d)
    return items


_OSM_TYPE = {"N": "node", "W": "way", "R": "relation", "node": "node", "way": "way", "relation": "relation"}


def _first_phone(tags: dict) -> str | None:
    raw = tags.get("phone") or tags.get("contact:phone") or tags.get("contact:mobile") or tags.get("mobile")
    return (raw.split(";")[0].strip() or None) if raw else None


async def _contact_tags(results: list[dict]) -> None:
    """Fill phone / website / opening hours from the OSM API (<= 3 batched calls). Best effort."""
    want: dict[str, list[str]] = {"node": [], "way": [], "relation": []}
    by_id: dict[str, dict] = {}
    for r in results:
        if r["phone"] and r["website"]:
            continue
        typ, _, num = r["id"].removeprefix("osm:").partition("/")
        typ = _OSM_TYPE.get(typ)
        if typ and num.isdigit():
            want[typ].append(num)
            by_id[f"{typ}/{num}"] = r

    async def fetch(typ: str, ids: list[str]) -> list[dict]:
        resp = await shared_client().get(
            f"{OSM_API}/{typ}s.json",
            params={f"{typ}s": ",".join(ids)},
            headers={"User-Agent": USER_AGENT},
            timeout=10,
        )
        return resp.json().get("elements", []) if resp.status_code == 200 else []

    jobs = [fetch(t, ids[:100]) for t, ids in want.items() if ids]
    for batch in await asyncio.gather(*jobs, return_exceptions=True):
        if isinstance(batch, BaseException):
            continue
        for el in batch:
            r = by_id.get(f"{el.get('type')}/{el.get('id')}")
            if not r:
                continue
            tags = el.get("tags") or {}
            r["phone"] = r["phone"] or _first_phone(tags)
            r["website"] = r["website"] or tags.get("website") or tags.get("contact:website")
            r["opening_hours_listed"] = r["opening_hours_listed"] or tags.get("opening_hours")


def _kind_of(item: dict, wanted: str) -> str:
    name = (item.get("name") or "").lower()
    t = item.get("type") or ""
    if LAB_NAME.search(name) or t in {"laboratory", "sample_collection"}:
        return "lab"
    if t in {"pharmacy", "chemist", "medical_supply"}:
        return "pharmacy"
    if t == "hospital":
        return "hospital"
    if t in {"clinic", "doctors", "doctor", "centre", "dentist"}:
        return "clinic"
    return wanted


def _keep(found: str, wanted: str) -> bool:
    if wanted == "lab":
        return found in {"lab", "hospital"}  # hospitals usually have a lab; general clinics don't
    if wanted == "clinic":
        return found in {"clinic", "lab"}
    return found == wanted


def _address(display_name: str, name: str) -> str:
    parts = [p.strip() for p in display_name.split(",")]
    if parts and parts[0] == name:
        parts = parts[1:]
    return ", ".join(parts[:4])


async def search(lat: float, lng: float, kind: Kind, radius_km: float = 5, limit: int = 40) -> list[dict]:
    key = (kind, round(lat, 2), round(lng, 2), radius_km)
    hit = _cache.get(key)
    if hit and time.monotonic() - hit[0] < CACHE_SECONDS:
        return hit[1][:limit]

    try:
        items = await _photon_all(kind, lat, lng, radius_km)
    except PlacesError as exc:
        status["provider"] = f"fallback ({exc})"
        items = await _nominatim_all(kind, lat, lng, radius_km)

    seen: set[str] = set()
    results: list[dict] = []
    for it in items:
        osm_id = f"{it.get('osm_type')}/{it.get('osm_id')}"
        name = (it.get("name") or "").strip()
        if osm_id in seen or not name:
            continue
        seen.add(osm_id)
        found = _kind_of(it, kind)
        if not _keep(found, kind):
            continue
        tags = it.get("extratags") or {}
        plat, plng = float(it["lat"]), float(it["lon"])
        results.append(
            {
                "id": f"osm:{osm_id}",
                "name": name,
                "kind": found,
                "latitude": plat,
                "longitude": plng,
                "distance_km": round(haversine_km(lat, lng, plat, plng), 1),
                "address": _address(it.get("display_name") or "", name),
                "phone": _first_phone(tags),
                "website": tags.get("website") or tags.get("contact:website"),
                "opening_hours_listed": tags.get("opening_hours"),
                "source": "openstreetmap",
                "is_demo": False,
            }
        )
    if kind == "lab":  # real labs first; hospitals (which have labs) after
        results.sort(key=lambda r: (r["kind"] != "lab", r["distance_km"]))
    else:
        results.sort(key=lambda r: r["distance_km"])
    results = [r for r in results if r["distance_km"] <= radius_km * 1.5][:MAX_RESULTS]
    try:
        await _contact_tags(results)
    except (httpx.HTTPError, ValueError):
        pass  # contacts are a bonus; the list still works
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
