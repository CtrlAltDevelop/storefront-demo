"""Demo integration: committed shop purchases queue package webhook deliveries."""

import json
from typing import Any

from django.apps import apps
from django.contrib.auth import get_user_model
from django.core.serializers.json import DjangoJSONEncoder


def on_order_paid(sender: Any, **kwargs: Any) -> None:
    from apps.webhooks.services import emit

    payload = kwargs.get("order") or {}
    user = get_user_model().objects.filter(pk=payload.get("user_id")).first()
    if user:
        emit(user, "shop.order.paid", json.loads(json.dumps(payload, cls=DjangoJSONEncoder)))


def connect() -> None:
    if apps.is_installed("apps.shop") and apps.is_installed("apps.webhooks"):
        from apps.shop.signals import order_paid

        order_paid.connect(on_order_paid, dispatch_uid="storefront_demo.order_paid")
