import os

import requests

BASE = os.environ.get("QA_BASE_URL", "http://localhost:8080").rstrip("/")
ENV = os.environ.get("QA_ENV", "")


def test_health():
    assert requests.get(f"{BASE}/health", timeout=5).text.strip() == "ok"


def test_ready():
    assert requests.get(f"{BASE}/ready", timeout=5).json()["ready"] is True


def test_ready_reports_postgres():
    body = requests.get(f"{BASE}/ready", timeout=5).json()
    assert body["ready"] is True
    assert body["store"] == "postgres"


def test_it_is_the_environment_it_says():
    if ENV:
        assert requests.get(f"{BASE}/ready", timeout=5).json()["env"] == ENV


def test_visits_counts_up():
    first = requests.get(f"{BASE}/visits", timeout=5).json()["visits"]
    second = requests.get(f"{BASE}/visits", timeout=5).json()["visits"]
    assert second == first + 1


def test_visits_are_stored_in_postgres():
    result = requests.get(f"{BASE}/visits", timeout=5)
    assert result.status_code == 200
    assert result.json()["store"] == "postgres"


def test_unknown_route_is_404():
    assert requests.get(f"{BASE}/nope", timeout=5).status_code == 404


def test_post_to_health_endpoint_is_not_allowed():
    assert requests.post(f"{BASE}/health", timeout=5).status_code == 405
