from app import app


def client():
    return app.test_client()


def test_health():
    r = client().get("/health")
    assert r.status_code == 200
    assert r.get_json()["service"] == "product-service"


def test_list_products():
    r = client().get("/products")
    assert r.status_code == 200
    assert len(r.get_json()) == 3


def test_get_product():
    r = client().get("/products/1")
    assert r.status_code == 200
    assert r.get_json()["name"] == "Terraform Book"


def test_product_not_found():
    assert client().get("/products/999").status_code == 404
