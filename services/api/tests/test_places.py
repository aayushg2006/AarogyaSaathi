"""OpenStreetMap search: shaping, ranking, caching, and failure handling (no network)."""

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.services import places

FAKE = [
    {
        "osm_type": "node",
        "osm_id": 1,
        "name": "Shukla Diagnostic Centre",
        "type": "clinic",
        "lat": "19.2300",
        "lon": "72.8580",
        "display_name": "Shukla Diagnostic Centre, S V Road, Borivali, Mumbai",
        "extratags": {"phone": "+91 22 0000 0000"},
    },
    {
        "osm_type": "node",
        "osm_id": 2,
        "name": "City Hospital",
        "type": "hospital",
        "lat": "19.2500",
        "lon": "72.8600",
        "display_name": "City Hospital, Dahisar, Mumbai",
        "extratags": {},
    },
    {
        "osm_type": "node",
        "osm_id": 1,
        "name": "Shukla Diagnostic Centre",
        "type": "clinic",
        "lat": "19.2300",
        "lon": "72.8580",
        "display_name": "dup",
        "extratags": {},
    },
    {"osm_type": "way", "osm_id": 3, "name": "", "type": "clinic", "lat": "19.23", "lon": "72.85", "display_name": "x"},
]


@pytest.fixture(autouse=True)
def fake_nominatim(monkeypatch):
    """Photon is down in these tests, so search uses the (faked) Nominatim path."""
    calls = []

    async def fake(path, params):
        calls.append((path, params.get("q")))
        return FAKE

    async def photon_down(*a, **k):
        raise places.PlacesError("photon http 503")

    async def no_contacts(results):
        return None

    places._cache.clear()
    places._nominatim_down_until = 0.0
    monkeypatch.setattr(places, "_nominatim", fake)
    monkeypatch.setattr(places, "_photon_all", photon_down)
    monkeypatch.setattr(places, "_contact_tags", no_contacts)
    return calls


async def test_lab_search_dedups_ranks_labs_first_and_skips_unnamed(fake_nominatim):
    out = await places.search(19.2290, 72.8573, "lab", radius_km=5)
    assert [r["name"] for r in out] == ["Shukla Diagnostic Centre", "City Hospital"]
    assert out[0]["kind"] == "lab" and out[0]["phone"] and out[0]["source"] == "openstreetmap"
    assert out[0]["address"].startswith("S V Road")


async def test_results_are_cached(fake_nominatim):
    await places.search(19.2290, 72.8573, "pharmacy")
    n = len(fake_nominatim)
    await places.search(19.2291, 72.8574, "pharmacy")  # same rounded cell
    assert len(fake_nominatim) == n


def test_route_reports_unavailable(monkeypatch):
    async def boom(*a, **k):
        raise places.PlacesError("down")

    monkeypatch.setattr(places, "search", boom)
    r = TestClient(app).get("/api/v1/places/search", params={"lat": 19.2, "lng": 72.8})
    assert r.status_code == 503 and r.json()["error"]["code"] == "places_unavailable"


def test_route_returns_note_and_attribution():
    r = TestClient(app).get("/api/v1/places/search", params={"lat": 19.2290, "lng": 72.8573, "kind": "lab"})
    body = r.json()
    assert r.status_code == 200 and "not verified" in body["note"] and "OpenStreetMap" in body["attribution"]


async def test_falls_back_to_photon_when_nominatim_fails(monkeypatch):
    async def down(path, params):
        raise places.PlacesError("nominatim http 403")

    async def photon(path, params):
        return [
            {
                "osm_type": "N",
                "osm_id": 9,
                "name": "Photon Diagnostics",
                "type": "clinic",
                "lat": 19.23,
                "lon": 72.858,
                "display_name": "Photon Diagnostics, Borivali",
                "extratags": {},
            }
        ]

    places._cache.clear()
    places._nominatim_down_until = 0.0
    monkeypatch.setattr(places, "_nominatim", down)
    monkeypatch.setattr(places, "_photon", photon)
    out = await places.search(19.2290, 72.8573, "lab")
    assert [r["name"] for r in out] == ["Photon Diagnostics"]
    places._nominatim_down_until = 0.0


async def test_photon_tag_search_filters_kind_and_adds_contacts(monkeypatch):
    async def photon_all(kind, lat, lng, radius_km):
        return [
            {
                "osm_type": "N",
                "osm_id": 11,
                "name": "Apex Pathology Lab",
                "type": "clinic",
                "lat": 19.231,
                "lon": 72.858,
                "display_name": "Apex Pathology Lab, Borivali",
            },
            {
                "osm_type": "N",
                "osm_id": 12,
                "name": "Dr Rao Clinic",
                "type": "clinic",
                "lat": 19.232,
                "lon": 72.858,
                "display_name": "Dr Rao Clinic, Borivali",
            },
            {
                "osm_type": "W",
                "osm_id": 13,
                "name": "Lifeline Hospital",
                "type": "hospital",
                "lat": 19.24,
                "lon": 72.86,
                "display_name": "Lifeline Hospital, Dahisar",
            },
        ]

    class Resp:
        status_code = 200

        def __init__(self, els):
            self._els = els

        def json(self):
            return {"elements": self._els}

    class Client:
        async def get(self, url, params=None, headers=None, timeout=None):
            if "nodes" in url:
                return Resp(
                    [{"type": "node", "id": 11, "tags": {"phone": "+91 22 1111 2222;+91 98", "website": "x.in"}}]
                )
            return Resp([])

    places._cache.clear()
    monkeypatch.setattr(places, "_photon_all", photon_all)
    monkeypatch.setattr(places, "_contact_tags", _real_contact_tags)
    monkeypatch.setattr(places, "shared_client", lambda: Client())
    out = await places.search(19.2290, 72.8573, "lab")
    assert [r["name"] for r in out] == ["Apex Pathology Lab", "Lifeline Hospital"]  # plain clinic dropped
    assert out[0]["phone"] == "+91 22 1111 2222" and out[0]["website"] == "x.in"
    assert out[1]["phone"] is None


_real_contact_tags = places._contact_tags
