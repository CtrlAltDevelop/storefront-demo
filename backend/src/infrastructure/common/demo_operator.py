"""Explicit operator adapters for the local storefront showcase.

The package deliberately exposes no customer catalogue-write or settlement API.
These demo-only endpoints bridge authenticated model permissions to the existing
admin services. No movement, stock reservation or order state is edited directly.
They are disabled outside the explicitly opted-in DEBUG demo deployment.
"""

import os
from decimal import Decimal
from typing import Literal
from uuid import UUID

from django.conf import settings
from django.contrib.auth import get_user_model
from django.shortcuts import get_object_or_404
from ninja import Router, Schema
from ninja.errors import HttpError

from infrastructure.auth.core.sessions import api_auth

router = Router(auth=api_auth)


def operator(request, permission):
    if not settings.DEBUG or os.getenv("STOREFRONT_DEMO_INBOX") != "true":
        raise HttpError(404, "Not found")
    if not request.user.is_staff or not request.user.has_perm(permission):
        raise HttpError(403, "This operation requires the corresponding operator permission.")


def run(call, *args, **kwargs):
    from apps.shop.services import ShopNotFound, ShopRefused
    from apps.wallet.services import WalletError

    try:
        return call(*args, **kwargs)
    except (WalletError, ShopNotFound, ShopRefused) as exc:
        raise HttpError(getattr(exc, "status", 400), str(exc)) from None


@router.get("/finance")
def finance(request, offset: int = 0):
    operator(request, "wallet.view_walletentry")
    from apps.wallet.models import Wallet, WalletEntry
    from apps.wallet.services import entry_payload, wallet_service

    offset = max(0, offset)
    page_size = 25
    return {
        "entry_count": WalletEntry.objects.count(),
        "wallet_count": Wallet.objects.count(),
        "queue_count": WalletEntry.objects.awaiting_approval().count(),
        "entries": [
            entry_payload(e)
            for e in WalletEntry.objects.select_related("wallet", "payment_method", "network")
            .prefetch_related("charges")
            .order_by("-created_at")[offset : offset + page_size]
        ],
        "wallets": [
            {
                "id": str(w.pk),
                "account": str(w.user_id),
                "username": w.user.username,
                "status": w.status,
                "currency": w.currency,
            }
            for w in Wallet.objects.select_related("user").order_by("created_at")[
                offset : offset + page_size
            ]
        ],
        "queue": wallet_service.awaiting_approval(limit=page_size, offset=offset),
    }


class MovementDecision(Schema):
    action: Literal["approve", "reject", "settle", "fail", "expire", "reverse"]
    reason: str
    external_reference: str = ""


@router.post("/movements/{entry_id}/decision")
def decide_movement(request, entry_id: UUID, payload: MovementDecision):
    operator(request, "wallet.change_walletentry")
    from apps.wallet.models import WalletEntry
    from apps.wallet.services import wallet_service

    if not payload.reason.strip():
        raise HttpError(400, "Explain the decision for the audit record.")
    entry = get_object_or_404(WalletEntry.objects.select_related("wallet__user"), pk=entry_id)
    if payload.action in {"approve", "reject"}:
        return run(
            getattr(wallet_service, payload.action), entry_id, by=request.user, note=payload.reason
        )
    if payload.action == "reverse":
        return run(wallet_service.reverse_entry, entry_id, by=request.user, reason=payload.reason)
    if payload.action == "expire":
        return run(wallet_service.expire_entry, entry_id, by=request.user, reason=payload.reason)
    if payload.action == "settle":
        return run(
            wallet_service.settle,
            entry.wallet.user,
            entry_id,
            by=request.user,
            external_reference=payload.external_reference,
        )
    return run(
        wallet_service.fail, entry.wallet.user, entry_id, by=request.user, reason=payload.reason
    )


class WalletDecision(Schema):
    status: Literal["active", "frozen", "closed"]
    reason: str


@router.post("/wallets/{wallet_id}/status")
def wallet_status(request, wallet_id: UUID, payload: WalletDecision):
    operator(request, "wallet.change_wallet")
    from apps.wallet.services import wallet_service

    if not payload.reason.strip():
        raise HttpError(400, "A wallet status change needs a reason.")
    return run(
        wallet_service.set_wallet_status,
        wallet_id,
        payload.status,
        by=request.user,
        reason=payload.reason,
    )


class Adjustment(Schema):
    account: UUID
    kind: str
    amount: Decimal
    reference: str
    reason: str


@router.post("/adjustments")
def adjust(request, payload: Adjustment):
    operator(request, "wallet.add_balanceadjustment")
    from apps.wallet.services import wallet_service

    user = get_object_or_404(get_user_model(), pk=payload.account)
    return run(
        wallet_service.adjust,
        user,
        kind=payload.kind,
        amount=payload.amount,
        reference=payload.reference,
        reason=payload.reason,
        by=request.user,
    )


@router.get("/orders")
def orders(request, status: str = "", search: str = "", offset: int = 0):
    operator(request, "shop.view_order")
    from django.db.models import Q

    from apps.shop.models import Order

    matches = Order.objects.select_related("user").order_by("-created_at")
    if status:
        matches = matches.filter(status=status)
    if search.strip():
        matches = matches.filter(Q(number__icontains=search) | Q(user__username__icontains=search))
    offset = max(0, offset)
    return {
        "total": matches.count(),
        "items": [
            {
                "number": o.number,
                "status": o.status,
                "total": str(o.total),
                "currency": o.currency,
                "account": o.user.username,
                "created_at": o.created_at.isoformat(),
            }
            for o in matches[offset : offset + 25]
        ],
    }


class OrderDecision(Schema):
    action: Literal["settle", "process", "ship", "complete", "cancel", "refund"]
    reason: str = ""
    carrier: str = ""
    tracking_number: str = ""
    tracking_url: str = ""


@router.post("/orders/{number}/decision")
def decide_order(request, number: str, payload: OrderDecision):
    operator(request, "shop.change_order")
    from apps.shop.models import Order
    from apps.shop.services import shop_service

    order = get_object_or_404(Order.objects.select_related("user"), number=number)
    # The package service owns stock release, coupon use, invoice/payment state
    # and transition refusal. Only the authenticated operator becomes actor.
    if payload.action == "settle":
        run(shop_service.settle_order, order, actor=request.user)
    elif payload.action == "process":
        run(shop_service.start_processing, order, actor=request.user, note=payload.reason)
    elif payload.action == "ship":
        run(
            shop_service.ship_order,
            order,
            actor=request.user,
            note=payload.reason,
            carrier=payload.carrier,
            tracking_number=payload.tracking_number,
            tracking_url=payload.tracking_url,
        )
    elif payload.action == "complete":
        run(shop_service.complete_order, order, actor=request.user, note=payload.reason)
    elif payload.action == "refund":
        run(shop_service.refund_order, order, actor=request.user, reason=payload.reason)
    else:
        run(shop_service.advance_order, order, "cancelled", actor=request.user, note=payload.reason)
    return shop_service.order(order.user, number)


@router.get("/studio/{area}")
def studio(request, area: Literal["catalogue", "content", "reviews"], offset: int = 0):
    """Record pickers lead directly into the package's model-aware editors."""
    permission = {
        "catalogue": "shop.view_product",
        "content": "cms.view_page",
        "reviews": "shop.view_review",
    }[area]
    operator(request, permission)
    offset = max(0, offset)
    if area == "catalogue":
        from apps.shop.models import Product

        matches = Product.objects.select_related("category").order_by("name")
        items = [
            {
                "id": str(p.pk),
                "name": p.name,
                "slug": p.slug,
                "status": p.status,
                "price": str(p.price),
                "stock": p.stock,
                "has_variants": p.has_variants,
                "category": p.category.name,
            }
            for p in matches[offset : offset + 25]
        ]
    elif area == "content":
        from apps.cms.models import Page
        from apps.cms.preview import make_token

        matches = Page.objects.order_by("order", "slug")
        items = [
            {
                "id": str(p.pk),
                "name": str(p),
                "slug": p.slug,
                "status": p.status,
                "is_live": p.is_live,
                "published_at": p.published_at.isoformat() if p.published_at else "",
                "preview": make_token(p.slug, p.pk),
            }
            for p in matches[offset : offset + 25]
        ]
    else:
        from apps.shop.models import Review

        matches = Review.objects.select_related("product", "user").order_by("-created_at")
        items = [
            {
                "id": str(r.pk),
                "product": r.product.name,
                "title": r.title,
                "body": r.body,
                "rating": r.rating,
                "status": r.status,
                "author": r.user.username,
            }
            for r in matches[offset : offset + 25]
        ]
    return {"total": matches.count(), "items": items}


class PublicationDecision(Schema):
    publish: bool


@router.post("/pages/{page_id}/publication")
def page_publication(request, page_id: UUID, payload: PublicationDecision):
    operator(request, "cms.change_page")
    from django.core.exceptions import ValidationError
    from django.utils import timezone

    from apps.cms.models import Page

    page = get_object_or_404(Page, pk=page_id)
    try:
        # Exactly the model methods the native editor's actions use, including
        # validation and scheduling semantics. Do not overwrite content fields.
        if payload.publish:
            if not page.is_live:
                page.publish(at=timezone.now())
        else:
            page.unpublish()
        page.save()
    except ValidationError as exc:
        raise HttpError(400, "; ".join(exc.messages)) from None
    return {"id": str(page.pk), "status": page.status, "is_live": page.is_live}


@router.post("/reviews/{review_id}/publication")
def review_publication(request, review_id: UUID, payload: PublicationDecision):
    operator(request, "shop.change_review")
    from django.contrib import admin

    from apps.shop.models import Review

    row = get_object_or_404(Review, pk=review_id)
    # The package's moderation action recomputes ratings and announces a review
    # only on the transition to approved, so club rewards retain their rules.
    admin.site._registry[Review]._moderate(
        request, Review.objects.filter(pk=row.pk), "approved" if payload.publish else "rejected"
    )
    row.refresh_from_db()
    return {"id": str(row.pk), "status": row.status}
