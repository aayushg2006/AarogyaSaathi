from math import asin, cos, radians, sin, sqrt

EARTH_RADIUS_KM = 6371.0088


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    """Straight-line distance; the UI must label it 'approx.'"""
    dlat, dlng = radians(lat2 - lat1), radians(lng2 - lng1)
    a = sin(dlat / 2) ** 2 + cos(radians(lat1)) * cos(radians(lat2)) * sin(dlng / 2) ** 2
    return 2 * EARTH_RADIUS_KM * asin(sqrt(a))


def rank_by_distance(rows: list[dict], lat: float, lng: float, radius_km: float, limit: int) -> list[dict]:
    out = []
    for r in rows:
        d = haversine_km(lat, lng, float(r["latitude"]), float(r["longitude"]))
        if d <= radius_km:
            out.append({**r, "distance_km": round(d, 1)})
    out.sort(key=lambda r: r["distance_km"])
    return out[:limit]
