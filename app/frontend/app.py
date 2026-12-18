"""Frontend / API gateway - trang chu + chuyen tiep request toi cac service."""
import os

import requests
from flask import Flask, Response, jsonify, request

app = Flask(__name__)
PRODUCT_URL = os.environ.get("PRODUCT_SERVICE_URL", "http://product-service:5001")
ORDER_URL = os.environ.get("ORDER_SERVICE_URL", "http://order-service:5002")


def proxy(url):
    try:
        resp = requests.request(
            request.method, url, json=request.get_json(silent=True), timeout=3
        )
    except requests.RequestException:
        return jsonify(error="upstream unavailable"), 502
    return Response(resp.content, resp.status_code, content_type=resp.headers.get("Content-Type"))


@app.get("/")
def index():
    return jsonify(app="NT548 microservices demo", endpoints=["/api/products", "/api/orders"])


@app.get("/health")
def health():
    return jsonify(status="ok", service="frontend")


@app.get("/api/products")
def products():
    return proxy(f"{PRODUCT_URL}/products")


@app.route("/api/orders", methods=["GET", "POST"])
def orders():
    return proxy(f"{ORDER_URL}/orders")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
