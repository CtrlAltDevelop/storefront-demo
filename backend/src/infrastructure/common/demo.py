"""Development-only inbox for the package's local email and SMS delivery adapters.

This adapter exposes messages only when DEBUG and an explicit demo switch are on.
It is deliberately not part of a generated production API.
"""

import os
from typing import Any

from django.conf import settings
from django.http import HttpRequest
from ninja import Router
from ninja.errors import HttpError

from infrastructure.auth.core.sessions import api_auth
from infrastructure.common.demo_operator import router as operator_router

router = Router()


@router.get("/inbox", summary="Read local demo email and SMS deliveries")
def inbox(request: HttpRequest) -> dict[str, Any]:
    if not settings.DEBUG or os.getenv("STOREFRONT_DEMO_INBOX") != "true":
        raise HttpError(404, "Not found")
    from infrastructure.auth.core.delivery import outbox

    return {
        "messages": [
            {
                "channel": m.channel,
                "destination": m.destination,
                "subject": m.subject,
                "body": m.body,
            }
            for m in reversed(outbox[-30:])
        ]
    }


@router.get("/directory", summary="Read the three local demo identities")
def directory(request: HttpRequest) -> dict[str, Any]:
    if not settings.DEBUG or os.getenv("STOREFRONT_DEMO_INBOX") != "true":
        raise HttpError(404, "Not found")
    from django.contrib.auth import get_user_model

    return {
        "accounts": list(
            get_user_model()
            .objects.filter(
                username__in=["shopper@example.test", "agent@example.test", "member@example.test"]
            )
            .values("id", "username", "is_staff")
        )
    }


# Operator-only bridge: the package's admin services remain the sole writers.

router.add_router("/operator", operator_router)


@router.get("/connections")
def connections(request: HttpRequest) -> list[dict[str, Any]]:
    """Show only this account's provider links and non-secret readiness flags."""
    if not settings.DEBUG or os.getenv("STOREFRONT_DEMO_INBOX") != "true":
        raise HttpError(404, "Not found")
    from django.apps import apps

    from infrastructure.auth.core.sessions import resolve_request_user

    caller = resolve_request_user(request)
    providers = []
    for name, model in [
        ("google", "GoogleAccount"),
        ("apple", "AppleAccount"),
        ("microsoft", "MicrosoftAccount"),
        ("github", "GitHubAccount"),
    ]:
        cls = apps.get_model(f"oauth_{name}", model)
        linked = cls.objects.filter(user=caller).first() if caller is not None else None
        value = str(
            getattr(settings, f"{name.upper()}_OAUTH_CLIENT_ID", "")
            or os.getenv(f"{name.upper()}_OAUTH_CLIENT_ID", "")
        )
        configured = bool(value) and not any(
            word in value.lower() for word in ("demo", "placeholder", "replace", "your-")
        )
        providers.append(
            {
                "provider": name,
                "linked": linked is not None,
                "display_name": getattr(linked, "display_name", "") if linked else "",
                "configured": configured,
            }
        )
    return providers


@router.get("/transport-health", auth=api_auth)
def transport_health(request: HttpRequest) -> dict[str, Any]:
    """Probe the actual loopback gRPC server; never dial a client-supplied host."""
    if not settings.DEBUG or os.getenv("STOREFRONT_DEMO_INBOX") != "true":
        raise HttpError(404, "Not found")
    import grpc
    from google.protobuf.empty_pb2 import Empty

    from infrastructure.common.grpc.common_pb2_grpc import HealthControllerStub

    try:
        with grpc.insecure_channel(f"127.0.0.1:{settings.GRPC_PORT}") as channel:
            report = HealthControllerStub(channel).Readiness(Empty(), timeout=3)
            return {
                "transport": "gRPC",
                "status": report.status,
                "is_ready": report.is_ready,
                "checks": dict(report.checks),
            }
    except grpc.RpcError:
        return {"transport": "gRPC", "status": "unavailable", "is_ready": False, "checks": {}}
