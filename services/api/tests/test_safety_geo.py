from app.safety.emergency import emergency_message, is_emergency
from app.services.geo import haversine_km, rank_by_distance


def test_emergency_detects_english_hinglish_hindi_marathi():
    assert is_emergency("I have severe chest pain")
    assert is_emergency("seene mein bahut dard hai")
    assert is_emergency("मुझे सीने में बहुत दर्द है")
    assert is_emergency("छातीत खूप दुखत आहे")


def test_routine_questions_are_not_emergencies():
    assert not is_emergency("CBC test kahan hoga?")
    assert not is_emergency("Ab mujhe kya karna hai?")


def test_emergency_message_falls_back_to_english():
    assert "112" in emergency_message("xx")
    assert "112" in emergency_message("mr")


def test_haversine_known_distance():
    # Borivali station to Andheri station is roughly 12-13 km in a straight line.
    d = haversine_km(19.2290, 72.8573, 19.1197, 72.8464)
    assert 11.5 < d < 13.5


def test_rank_by_distance_filters_and_sorts():
    rows = [
        {"name": "far", "latitude": 19.0, "longitude": 72.8},
        {"name": "near", "latitude": 19.2295, "longitude": 72.8580},
        {"name": "mid", "latitude": 19.2100, "longitude": 72.8500},
    ]
    out = rank_by_distance(rows, 19.2290, 72.8573, radius_km=5, limit=10)
    assert [r["name"] for r in out] == ["near", "mid"]
    assert out[0]["distance_km"] <= out[1]["distance_km"]
