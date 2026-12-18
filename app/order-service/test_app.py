from unittest.mock import patch

import requests

import app as order_app


def client():
    order_app.ORDERS.clear()
    return order_app.app.test_client()


def test_health():
    assert client().get("/health").status_code == 200


def test_create_order():
    with patch.object(order_app, "fetch_product", return_value={"name": "Mug", "price": 10.0}):
        r = client().post("/orders", json={"product_id": 2, "quantity": 3})
    assert r.status_code == 201
    assert r.get_json()["total"] == 30.0


def test_invalid_payload():
    assert client().post("/orders", json={"product_id": "x"}).status_code == 400


def test_product_not_found():
    with patch.object(order_app, "fetch_product", return_value=None):
        assert client().post("/orders", json={"product_id": 9}).status_code == 404


def test_product_service_down():
    with patch.object(order_app, "fetch_product", side_effect=requests.ConnectionError):
        assert client().post("/orders", json={"product_id": 1}).status_code == 503


def test_list_orders():
    c = client()
    assert c.get("/orders").get_json() == []
