from unittest.mock import MagicMock, patch

import requests

import app as fe


def test_index():
    r = fe.app.test_client().get("/")
    assert r.status_code == 200
    assert "/api/products" in r.get_json()["endpoints"]


def test_health():
    assert fe.app.test_client().get("/health").get_json()["service"] == "frontend"


def test_products_proxy():
    fake = MagicMock(content=b'[{"id":1}]', status_code=200, headers={"Content-Type": "application/json"})
    with patch.object(fe.requests, "request", return_value=fake):
        r = fe.app.test_client().get("/api/products")
    assert r.status_code == 200
    assert r.get_json() == [{"id": 1}]


def test_upstream_down():
    with patch.object(fe.requests, "request", side_effect=requests.ConnectionError):
        assert fe.app.test_client().get("/api/orders").status_code == 502
