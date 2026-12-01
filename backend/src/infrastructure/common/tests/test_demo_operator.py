"""Exercise the demo's operator boundary against real package state machines."""

import pytest
from django.contrib.auth import get_user_model
from django.test import Client, RequestFactory, override_settings

from infrastructure.auth.core.sessions import issue_credentials

pytestmark = pytest.mark.django_db
BASE = "/api/v1/demo/operator"


def auth(user):
    token = issue_credentials(RequestFactory().post("/"), user, method="password").access_token
    return {"HTTP_AUTHORIZATION": f"Bearer {token}"}


@pytest.fixture
def people():
    model = get_user_model()
    return (
        model.objects.create_user(username="buyer"),
        model.objects.create_superuser(
            username="operator", email="operator@example.test", password="local-test-123"
        ),
    )


def test_operator_adapter_is_opt_in_and_permission_checked(people, monkeypatch):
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


def test_adjust_review_settle_reverse_and_status(people, monkeypatch):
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


def test_customer_cannot_write_operator_actions(people, monkeypatch):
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


def test_session_list_identifies_the_authenticated_device(people):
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
