"""The local-only social relay preserves the package CSRF and token boundary."""

import pytest
from django.contrib.auth import get_user_model
from django.test import Client, override_settings


@pytest.mark.django_db
def test_social_relay_only_targets_the_local_frontends(
    client: Client, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setenv("STOREFRONT_DEMO_INBOX", "true")
    with override_settings(DEBUG=True):
        assert client.get("/demo/social-return?origin=https://example.com").status_code == 404
        response = client.get("/demo/social-return?origin=http://localhost:5173")
        assert response.status_code == 200
        assert b"'X-CSRFToken':" in response.content
        assert b"__CSRF__" not in response.content
        assert b"__TARGET__" not in response.content
    with override_settings(DEBUG=False):
        assert client.get("/demo/social-return").status_code == 404


@pytest.mark.django_db
def test_social_session_exchanges_through_the_package_endpoint(client: Client) -> None:
    user = get_user_model().objects.create_user(
        username="relay@example.test", password="Demo-relay-123"
    )
    client.force_login(user)
    response = client.post(
        "/api/v1/auth/token/exchange", data="{}", content_type="application/json"
    )
    assert response.status_code == 200
    result = response.json()["data"]
    assert (result.get("credentials") or result)["access_token"]


@pytest.mark.django_db
def test_purchase_event_serializes_identifiers_for_the_webhook_queue() -> None:
    from uuid import uuid4

    from apps.webhooks.models import Delivery, Endpoint
    from infrastructure.common.demo_events import on_order_paid

    user = get_user_model().objects.create_user(username="events@example.test")
    Endpoint.objects.create(
        owner=user,
        url="https://example.test/demo",
        secret="demo",
        events=["shop.order.paid"],
        is_active=True,
    )
    order_id = uuid4()
    on_order_paid(None, order={"id": order_id, "user_id": user.pk, "total": "1000"})
    assert Delivery.objects.get().payload["id"] == str(order_id)
