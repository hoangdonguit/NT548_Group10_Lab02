"""Order service - tao don hang, goi product-service de lay gia."""
import os

import requests
from flask import Flask, jsonify, request

app = Flask(__name__)
PRODUCT_URL = os.environ.get("PRODUCT_SERVICE_URL", "http://product-service:5001")
ORDERS = []


def fetch_product(product_id):
    resp = requests.get(f"{PRODUCT_URL}/products/{product_id}", timeout=3)
    if resp.status_code != 200:
        return None
    return resp.json()


@app.get("/health")
def health():
    return jsonify(status="ok", service="order-service")


@app.get("/orders")
def list_orders():
    return jsonify(ORDERS)


@app.post("/orders")
def create_order():
    data = request.get_json(silent=True) or {}
    product_id = data.get("product_id")
    quantity = data.get("quantity", 1)
    if not isinstance(product_id, int) or not isinstance(quantity, int) or quantity < 1:
        return jsonify(error="product_id and quantity must be positive integers"), 400
    try:
        product = fetch_product(product_id)
    except requests.RequestException:
        return jsonify(error="product-service unavailable"), 503
    if product is None:
        return jsonify(error="product not found"), 404
    order = {
        "id": len(ORDERS) + 1,
        "product": product["name"],
        "quantity": quantity,
        "total": round(product["price"] * quantity, 2),
    }
    ORDERS.append(order)
    return jsonify(order), 201


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5002)
