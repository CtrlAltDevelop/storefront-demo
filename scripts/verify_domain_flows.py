"""Real local domain journeys, using a disposable buyer and fake funds.

Evidence excludes credentials, challenge codes and request bodies. No external
provider is contacted. The seeded shopper's basket is never modified.
"""

import json
import asyncio
import re
from urllib.parse import urlsplit
from pathlib import Path
from uuid import uuid4
import pyotp
from verify_live import call, results, tokens, rows


def remember(value):
    tokens["buyer"] = (value.get("credentials") or value)["access_token"]


def login(email, password, actor="buyer"):
    value = call(
        "POST", "auth/password/login", {"identifier": email, "password": password}, actor=None
    )
    if not value.get("requires_second_factor"):
        tokens[actor] = (value.get("credentials") or value)["access_token"]
    return value


def delivered(destination):
    return next(
        m["body"] for m in call("GET", "demo/inbox")["messages"] if m["destination"] == destination
    )


def code(destination):
    return re.search(r"\b\d{6}\b", delivered(destination)).group(0)


async def live_delivery():
    import websockets

    thread = call(
        "POST",
        "support",
        {"subject": "Domain live delivery QA", "body": "Verify live delivery."},
        actor="buyer",
    )
    async with (
        websockets.connect(
            "ws://127.0.0.1:8000/ws/support", subprotocols=["bearer", tokens["buyer"]]
        ) as support,
        websockets.connect(
            "ws://127.0.0.1:8000/ws/notifications", subprotocols=["bearer", tokens["buyer"]]
        ) as notifications,
    ):
        assert json.loads(await asyncio.wait_for(support.recv(), 5))["type"] == "ready"
        assert json.loads(await asyncio.wait_for(notifications.recv(), 5))["type"] == "ready"
        await support.send(json.dumps({"command": "subscribe", "ticket": thread["id"]}))
        while json.loads(await asyncio.wait_for(support.recv(), 5))["type"] != "subscribed":
            pass
        sent = call(
            "POST",
            f"support/{thread['id']}/messages",
            {"body": "Live transport QA reply"},
            actor="agent",
        )
        for _ in range(20):
            frame = json.loads(await asyncio.wait_for(support.recv(), 5))
            if frame.get("type") == "message" and frame.get("message", {}).get("id") == sent["id"]:
                break
        else:
            raise AssertionError("Support socket did not deliver the new message")
        for _ in range(20):
            frame = json.loads(await asyncio.wait_for(notifications.recv(), 5))
            if (
                frame.get("type") == "notification"
                and frame.get("notification", {}).get("body") == "Live transport QA reply"
            ):
                notice = frame["notification"]
                break
        else:
            raise AssertionError("Notification socket did not deliver the support update")
        call("POST", f"notifications/{notice['id']}/read", {}, actor="buyer")
        for _ in range(20):
            frame = json.loads(await asyncio.wait_for(notifications.recv(), 5))
            if frame.get("type") == "state":
                break
        else:
            raise AssertionError("Read state did not reach the connected device")
    call("POST", f"support/{thread['id']}/close", {}, actor="buyer")
    results.append(
        {
            "transport": "WebSocket",
            "scenario": "support reply, notification and read-state push",
            "passed": True,
        }
    )


def run():
    login("agent@example.test", "demo-pass-123", "agent")
    email = "domain-qa-" + uuid4().hex[:10] + "@example.test"
    password = "Domain-QA-password-123"
    remember(
        call(
            "POST",
            "auth/password/signup",
            {"identifier": email, "email": email, "password": password},
            actor=None,
        )
    )
    user = call("GET", "users/me", actor="buyer")
    for path in ["demo/operator/finance", "demo/operator/orders"]:
        call("GET", path, actor="buyer", expected=(403,))
    bonus = {
        "account": user["id"],
        "kind": "bonus",
        "amount": "100000000",
        "reference": "qa-" + uuid4().hex,
        "reason": "Disposable domain flow credit",
    }
    for _ in range(2):
        call("POST", "demo/operator/adjustments", bonus, actor="agent")
    before = call("GET", "wallet/balance", actor="buyer")["available"]
    assert float(before) == 100000000
    bank = {
        "method": "demo-bank-transfer",
        "amount": "100000",
        "currency": "IRR",
        "reference": "qa-" + uuid4().hex,
    }
    deposit = call("POST", "wallet/deposits", bank, actor="buyer")
    assert deposit["awaiting_approval"]
    path = f"demo/operator/movements/{deposit['id']}/decision"
    assert (
        call(
            "POST", path, {"action": "approve", "reason": "QA bank receipt checked"}, actor="agent"
        )["approval"]
        == "approved"
    )
    assert (
        call(
            "POST",
            path,
            {"action": "settle", "reason": "QA bank confirmation", "external_reference": "QA-bank"},
            actor="agent",
        )["status"]
        == "done"
    )
    call("POST", path, {"action": "reverse", "reason": "Undo QA deposit"}, actor="agent")
    assert call("GET", "wallet/balance", actor="buyer")["available"] == before
    for decision in ["reject", "fail", "expire"]:
        bank["reference"] = "qa-" + uuid4().hex
        entry = call("POST", "wallet/deposits", bank, actor="buyer")
        value = call(
            "POST",
            f"demo/operator/movements/{entry['id']}/decision",
            {"action": decision, "reason": "QA terminal state"},
            actor="agent",
        )
        assert value["status"] != "pending"
    wallet = call("GET", "wallet", actor="buyer")
    for status in ["frozen", "active"]:
        call(
            "POST",
            f"demo/operator/wallets/{wallet['id']}/status",
            {"status": status, "reason": "QA hold"},
            actor="agent",
        )
        if status == "frozen":
            call(
                "POST",
                "wallet/withdrawals",
                {**bank, "reference": "qa-" + uuid4().hex, "destination": "QA"},
                actor="buyer",
                expected=(409, 400),
            )
    address = call(
        "POST",
        "shop/addresses",
        {
            "label": "Domain QA",
            "full_name": "Domain QA",
            "phone": "+10000000000",
            "country": "IR",
            "city": "Tehran",
            "postal_code": "1234567890",
            "line1": "Disposable QA address",
        },
        actor="buyer",
    )
    shipping = rows(call("GET", "shop/shipping-methods", actor="buyer"))[0]
    call("POST", "shop/cart/items", {"product": "arc-desk-lamp", "quantity": 1}, actor="buyer")
    order = call(
        "POST",
        "shop/checkout",
        {"address": address["id"], "shipping_method": shipping["id"]},
        actor="buyer",
    )
    number = order["number"]
    call("POST", f"shop/orders/{number}/pay", {}, actor="buyer")
    for action, expected in [
        ("process", "processing"),
        ("ship", "shipped"),
        ("complete", "completed"),
        ("refund", "refunded"),
    ]:
        value = call(
            "POST",
            f"demo/operator/orders/{number}/decision",
            {
                "action": action,
                "reason": "QA fulfilment",
                "carrier": "QA carrier",
                "tracking_number": "QA123",
            },
            actor="agent",
        )
        assert value["status"] == expected
    assert call("GET", "wallet/balance", actor="buyer")["available"] == before
    setup = call("POST", "auth/2fa/totp/enroll", {}, actor="buyer")
    call(
        "POST", "auth/2fa/totp/confirm", {"code": pyotp.TOTP(setup["secret"]).now()}, actor="buyer"
    )
    recovery = call("POST", "auth/2fa/recovery/generate", {}, actor="buyer")["codes"]
    pending = login(email, password)
    assert pending["requires_second_factor"]
    remember(
        call(
            "POST",
            "auth/2fa/verify",
            {"login_ticket": pending["login_ticket"], "method": "recovery", "code": recovery[0]},
            actor=None,
        )
    )
    for method in ["totp", "recovery"]:
        call("DELETE", f"auth/2fa/{method}", actor="buyer")
    for method, destination in [
        ("email", email),
        ("sms", "+1555" + str(int(uuid4().hex[:6], 16)).zfill(7)[-7:]),
    ]:
        setup = call(
            "POST",
            f"auth/2fa/{method}/enroll",
            {"phone": destination} if method == "sms" else {},
            actor="buyer",
        )
        call(
            "POST",
            f"auth/2fa/{method}/confirm",
            {"ticket": setup["ticket"], "code": code(destination)},
            actor="buyer",
        )
        pending = login(email, password)
        call(
            "POST",
            "auth/2fa/challenge",
            {"login_ticket": pending["login_ticket"], "method": method},
            actor=None,
        )
        remember(
            call(
                "POST",
                "auth/2fa/verify",
                {
                    "login_ticket": pending["login_ticket"],
                    "method": method,
                    "code": code(destination),
                },
                actor=None,
            )
        )
        call("DELETE", f"auth/2fa/{method}", actor="buyer")
    for method in ["email-code", "magic-link"]:
        start = call("POST", f"auth/{method}/login/start", {"email": email}, actor=None)
        payload = (
            {"ticket": start["ticket"], "code": code(email)}
            if method == "email-code"
            else {"token": re.search(r"token=([^\s<>]+)", delivered(email)).group(1)}
        )
        endpoint = (
            f"auth/{method}/login/verify" if method == "email-code" else "auth/magic-link/verify"
        )
        remember(call("POST", endpoint, payload, actor=None))
    reset = call("POST", "auth/password/forgot", {"email": email}, actor=None)
    password = "Changed-domain-QA-password-123"
    call(
        "POST",
        "auth/password/reset",
        {"ticket": reset["ticket"], "code": code(email), "password": password},
        actor=None,
    )
    login(email, password)
    replacement = "Final-domain-QA-password-123"
    call(
        "POST",
        "auth/password/change",
        {"current_password": password, "new_password": replacement},
        actor="buyer",
    )
    login(email, replacement)
    login(email, replacement)  # A distinct second device for the revocation check.
    other = next(
        s for s in call("GET", "auth/token/sessions", actor="buyer")["sessions"] if not s["current"]
    )
    call("DELETE", "auth/token/sessions/" + other["session_id"], actor="buyer")
    phone = "+1556" + str(int(uuid4().hex[:6], 16)).zfill(7)[-7:]
    start = call("POST", "auth/sms-code/signup/start", {"phone": phone}, actor=None)
    signed = call(
        "POST",
        "auth/sms-code/signup/verify",
        {"ticket": start["ticket"], "code": code(phone)},
        actor=None,
    )
    tokens["phone"] = (signed.get("credentials") or signed)["access_token"]
    call("GET", "users/me", actor="phone")
    start = call("POST", "auth/sms-code/login/start", {"phone": phone}, actor=None)
    call(
        "POST",
        "auth/sms-code/login/verify",
        {"ticket": start["ticket"], "code": code(phone)},
        actor=None,
    )
    for area in ["catalogue", "content", "reviews"]:
        call("GET", "demo/operator/studio/" + area, actor="buyer", expected=(403,))
        call("GET", "demo/operator/studio/" + area, actor="agent")
    content = call("GET", "demo/operator/studio/content", actor="agent")
    draft = next((p for p in rows(content) if p["status"] == "draft"), None)
    if draft:
        page_path = "cms/pages/" + draft["slug"]
        call("GET", page_path, actor=None, expected=(404,))
        from urllib.parse import quote

        call("GET", page_path + "?preview=" + quote(draft["preview"]), actor=None)
        for publish, expected in [(True, 200), (False, 404)]:
            call(
                "POST",
                f"demo/operator/pages/{draft['id']}/publication",
                {"publish": publish},
                actor="agent",
            )
            call("GET", page_path, actor=None, expected=(expected,))
    reviews = call("GET", "demo/operator/studio/reviews", actor="agent")
    approved = next((r for r in rows(reviews) if r["status"] == "approved"), None)
    if approved:
        for publish in [False, True]:
            verdict = call(
                "POST",
                f"demo/operator/reviews/{approved['id']}/publication",
                {"publish": publish},
                actor="agent",
            )
            assert verdict["status"] == ("approved" if publish else "rejected")
    assert call("GET", "demo/transport-health", actor="buyer")["is_ready"]
    for query in [
        "query { me { username email profile { displayName } } }",
        "query { walletBalance { currency available settled incoming outgoing projected } }",
        "query { clubMembership { xp status club { name } } clubLeaderboard { position username xp } }",
        "query { unreadNotificationCount }",
    ]:
        value = call("POST", "/graphql", {"query": query}, actor="buyer")
        assert "errors" not in value, value
    asyncio.run(live_delivery())
    print("Domain journeys completed; disposable order", number)


if __name__ == "__main__":
    try:
        run()
    finally:
        target = Path(__file__).resolve().parents[1] / "docs/domain-flow-results.json"
        target.write_text(
            json.dumps({"target": "local disposable demo", "checks": [{**r, "path": urlsplit(r["path"]).path} if "path" in r else r for r in results]}, indent=2) + "\n"
        )
        print(f"{sum(r['passed'] for r in results)}/{len(results)} domain HTTP checks passed")
