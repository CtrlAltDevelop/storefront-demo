"""Exercise the demo's operator boundary against real package state machines."""

import pytest
from django.contrib.auth import get_user_model
from django.contrib.auth.models import AbstractBaseUser
from django.test import Client, RequestFactory, override_settings

from infrastructure.auth.core.sessions import issue_credentials

pytestmark = pytest.mark.django_db
BASE = "/api/v1/demo/operator"


def auth(user: AbstractBaseUser) -> dict[str, str]:
    token = issue_credentials(RequestFactory().post("/"), user, method="password").access_token
    return {"HTTP_AUTHORIZATION": f"Bearer {token}"}


@pytest.fixture
def people() -> tuple[AbstractBaseUser, AbstractBaseUser]:
    model = get_user_model()
    return (
        model.objects.create_user(username="buyer"),
        model.objects.create_superuser(
            username="operator", email="operator@example.test", password="local-test-123"
        ),
    )


def test_operator_adapter_is_opt_in_and_permission_checked(
    people: tuple[AbstractBaseUser, AbstractBaseUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    buyer, operator = people
    client = Client()
    monkeypatch.setenv("STOREFRONT_DEMO_INBOX", "true")
    with override_settings(DEBUG=True):
        for path in ["/finance", "/orders"]:
            assert client.get(BASE + path).status_code == 401
            assert client.get(BASE + path, **auth(buyer)).status_code == 403
            response = client.get(BASE + path, **auth(operator))
            assert response.status_code == 200, response.content
    with override_settings(DEBUG=False):
        assert client.get(BASE + "/finance", **auth(operator)).status_code == 404


def test_adjust_review_settle_reverse_and_status(
    people: tuple[AbstractBaseUser, AbstractBaseUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    from apps.wallet.services import wallet_service

    buyer, operator = people
    monkeypatch.setenv("STOREFRONT_DEMO_INBOX", "true")
    client = Client()
    headers = auth(operator)
    with override_settings(DEBUG=True):
        body = {
            "account": str(buyer.pk),
            "kind": "bonus",
            "amount": "100",
            "reference": "qa-bonus",
            "reason": "Demo credit",
        }
        response = client.post(
            BASE + "/adjustments", body, content_type="application/json", **headers
        )
        assert response.status_code == 200, response.content
        # Replaying the same idempotency key must never credit a second time.
        assert (
            client.post(
                BASE + "/adjustments", body, content_type="application/json", **headers
            ).status_code
            == 200
        )
        assert wallet_service.balance(buyer)["available"] == 100
        entry = response.json()["data"]
        response = client.post(
            BASE + f"/movements/{entry['id']}/decision",
            {"action": "reverse", "reason": "Undo QA bonus"},
            content_type="application/json",
            **headers,
        )
        assert response.status_code == 200, response.content
        assert wallet_service.balance(buyer)["available"] == 0
        wallet = wallet_service.summary(buyer)
        url = BASE + f"/wallets/{wallet['id']}/status"
        for status in ["frozen", "active", "closed"]:
            response = client.post(
                url,
                {"status": status, "reason": "QA lifecycle"},
                content_type="application/json",
                **headers,
            )
            assert response.status_code == 200, response.content
        response = client.post(
            url,
            {"status": "active", "reason": "Cannot reopen"},
            content_type="application/json",
            **headers,
        )
        assert response.status_code == 409


def test_customer_cannot_write_operator_actions(
    people: tuple[AbstractBaseUser, AbstractBaseUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    buyer, _ = people
    monkeypatch.setenv("STOREFRONT_DEMO_INBOX", "true")
    with override_settings(DEBUG=True):
        response = Client().post(
            BASE + "/adjustments",
            {
                "account": str(buyer.pk),
                "kind": "bonus",
                "amount": "100",
                "reference": "forbidden",
                "reason": "No",
            },
            content_type="application/json",
            **auth(buyer),
        )
        assert response.status_code == 403


def test_session_list_identifies_the_authenticated_device(
    people: tuple[AbstractBaseUser, AbstractBaseUser],
) -> None:
    """Ending another device must leave this request's credential usable."""
    buyer, _ = people
    other = issue_credentials(RequestFactory().post("/"), buyer, method="password")
    headers = auth(buyer)
    client = Client()
    response = client.get("/api/v1/auth/token/sessions", **headers)
    sessions = response.json()["data"]["sessions"]
    assert sum(s["current"] for s in sessions) == 1
    assert next(s for s in sessions if s["current"])["session_id"] != other.session_id
    response = client.delete("/api/v1/auth/token/sessions/" + other.session_id, **headers)
    assert response.status_code == 200
    assert client.get("/api/v1/users/me", **headers).status_code == 200


def test_editorial_publication_and_draft_preview(
    people: tuple[AbstractBaseUser, AbstractBaseUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    from apps.cms.models import Page

    buyer, operator = people
    monkeypatch.setenv("STOREFRONT_DEMO_INBOX", "true")
    page = Page.objects.create(name="QA draft", slug="qa-draft", title={"en-us": "QA draft"})
    client = Client()
    path = BASE + f"/pages/{page.pk}/publication"
    with override_settings(DEBUG=True):
        assert (
            client.post(
                path, {"publish": True}, content_type="application/json", **auth(buyer)
            ).status_code
            == 403
        )
        assert client.get("/api/v1/cms/pages/qa-draft").status_code == 404
        studio = client.get(BASE + "/studio/content", **auth(operator)).json()["data"]
        row = next(r for r in studio["items"] if r["id"] == str(page.pk))
        assert (
            client.get("/api/v1/cms/pages/qa-draft", {"preview": row["preview"]}).status_code == 200
        )
        for publish, expected in [(True, 200), (False, 404)]:
            response = client.post(
                path, {"publish": publish}, content_type="application/json", **auth(operator)
            )
            assert response.status_code == 200, response.content
            assert response.json()["data"]["is_live"] is publish
            assert client.get("/api/v1/cms/pages/qa-draft").status_code == expected


def test_review_publication_recomputes_product_ratings(
    people: tuple[AbstractBaseUser, AbstractBaseUser], monkeypatch: pytest.MonkeyPatch
) -> None:
    from apps.shop.models import Category, Product, Review

    buyer, operator = people
    monkeypatch.setenv("STOREFRONT_DEMO_INBOX", "true")
    category = Category.objects.create(name="QA category", slug="qa-category")
    product = Product.objects.create(
        category=category,
        name="QA product",
        slug="qa-product",
        sku="QA-P",
        price=10,
        status="active",
        stock=2,
    )
    review = Review.objects.create(
        product=product, user=buyer, rating=5, title="QA review", body="A useful product."
    )
    client = Client()
    path = BASE + f"/reviews/{review.pk}/publication"
    with override_settings(DEBUG=True):
        for area in ["catalogue", "content", "reviews"]:
            assert client.get(BASE + "/studio/" + area, **auth(buyer)).status_code == 403
        for publish, expected_count in [(True, 1), (True, 1), (False, 0)]:
            response = client.post(
                path, {"publish": publish}, content_type="application/json", **auth(operator)
            )
            assert response.status_code == 200, response.content
            product.refresh_from_db()
            assert product.rating_count == expected_count
