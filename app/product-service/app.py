"""Product service - quan ly danh sach san pham (du lieu trong bo nho)."""
from flask import Flask, jsonify

app = Flask(__name__)

PRODUCTS = {
    1: {"id": 1, "name": "Terraform Book", "price": 25.0},
    2: {"id": 2, "name": "Kubernetes Mug", "price": 9.5},
    3: {"id": 3, "name": "Docker Sticker", "price": 1.2},
}


@app.get("/health")
def health():
    return jsonify(status="ok", service="product-service")


@app.get("/products")
def list_products():
    return jsonify(list(PRODUCTS.values()))


@app.get("/products/<int:product_id>")
def get_product(product_id):
    product = PRODUCTS.get(product_id)
    if product is None:
        return jsonify(error="product not found"), 404
    return jsonify(product)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001)
