"""Exercise the running, disposable local demo through its HTTP boundary.

Run after seed_demo and run_demo.py. Credentials never appear in the report.
This complements the isolated package tests with the demo's actual configuration.
Only localhost is accepted; operations intentionally create labelled QA records.
"""

import json
import time
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

BASE = "http://127.0.0.1:8000"
PREFIX = "/api/v1/"
results = []
tokens = {}


def call(method, path, body=None, actor="shopper", expected=(200, 201, 204)):
    path = path if path.startswith("/") else PREFIX + path
    headers = {"Content-Type": "application/json"}
    if actor in tokens:
        headers["Authorization"] = "Bearer " + tokens[actor]
    request = Request(
        BASE + path,
        data=json.dumps(body).encode() if body is not None else None,
        headers=headers,
        method=method,
    )
    # Honour the real deployment's limiter; a comprehensive check must not
    # disable production behaviour just to finish its catalogue sweep faster.
    for attempt in range(4):
        try:
            response = urlopen(request, timeout=20)
        except HTTPError as error:
            response = error
        if response.status != 429 or attempt == 3:
            break
        response.read()
        time.sleep(min(60, max(1, int(response.headers.get("Retry-After", "60")))))
    raw = response.read()
    try:
        payload = json.loads(raw)
    except ValueError:
        payload = None
    ok = response.status in expected
    results.append({"method": method, "path": path, "status": response.status, "passed": ok})
    if not ok:
        raise AssertionError(f"{method} {path}: {response.status}: {str(payload)[:600]}")
    return payload.get("data", payload) if isinstance(payload, dict) else raw


def rows(value):
    if isinstance(value, list):
        return value
    for key in ("items", "results", "entries", "notifications", "accounts", "sessions"):
        if isinstance(value, dict) and isinstance(value.get(key), list):
            return value[key]
    raise AssertionError(f"Expected collection, got {str(value)[:200]}")


def run():
    for actor in ("shopper", "agent", "member"):
        login = call(
            "POST",
            "auth/password/login",
            {
                "identifier": actor + "@example.test",
                "password": "demo-pass-123",
            },
            actor=None,
        )
        tokens[actor] = (login.get("credentials") or login)["access_token"]

    schema = json.loads(urlopen(BASE + PREFIX + "openapi.json").read())
    # Every parameter-free read is exercised, including staff-only audit and
    # catalogue operations. Exchange needs a pair and is covered explicitly.
    for path, methods in schema["paths"].items():
        if "get" not in methods or "{" in path or "/oauth/" in path:
            continue
        if path.endswith("/wallet/exchange"):
            continue
        required = [p for p in methods["get"].get("parameters", []) if p.get("required")]
        if not required:
            call("GET", path, actor="agent")

    accounts = rows(call("GET", "demo/directory"))
    member = next(a["id"] for a in accounts if a["username"] == "member@example.test")
    agent = next(a["id"] for a in accounts if a["username"] == "agent@example.test")
    # Feature overrides are evaluated as the target user, not just accepted by
    # the administrator endpoint. Clearing restores the normal rollout rule.
    key = "qa-" + uuid4().hex[:10]
    call("PUT", "flags/" + key, {"is_enabled": False}, actor="agent")
    call("GET", "flags/" + key, actor="agent")
    call("PUT", f"flags/{key}/overrides/{member}", {"enabled": True}, actor="agent")
    flags = call("GET", "flags/me", actor="member")
    assert key in json.dumps(flags), flags
    call("PUT", f"flags/{key}/overrides/{member}", {"enabled": None}, actor="agent")
    call("DELETE", "flags/" + key, actor="agent")
    call("GET", "audit/entries", expected=(403,))

    notifications = rows(call("GET", "notifications"))
    for notification in notifications[:1]:
        path = "notifications/" + str(notification["id"])
        call("GET", path)
        for action in ("read", "unread", "dismiss", "restore"):
            call("POST", path + "/" + action, {})

    for club in rows(call("GET", "club/clubs")):
        call("GET", f"club/clubs/{club['slug']}/levels")
    address = call(
        "POST",
        "shop/addresses",
        {
            "label": "QA temporary",
            "full_name": "QA Demo",
            "phone": "+10000000000",
            "country": "IR",
            "city": "Tehran",
            "postal_code": "1234567890",
            "line1": "QA demonstration address",
        },
    )
    address_path = "shop/addresses/" + str(address["id"])
    previous = next(
        (
            a
            for a in rows(call("GET", "shop/addresses"))
            if a.get("is_default") and str(a["id"]) != str(address["id"])
        ),
        None,
    )
    call("PUT", address_path + "/default", {})
    call("PATCH", address_path, {"label": "QA edited"})
    if previous:
        call("PUT", f"shop/addresses/{previous['id']}/default", {})
    call("DELETE", address_path)

    # Create an isolated buyer to avoid changing the shopper's existing bag.
    buyer = "qa-" + uuid4().hex[:12] + "@example.test"
    signed = call(
        "POST",
        "auth/password/signup",
        {
            "email": buyer,
            "identifier": buyer,
            "password": "QA-demo-password-123",
        },
        actor=None,
    )
    tokens["buyer"] = (signed.get("credentials") or signed)["access_token"]
    call("POST", "shop/cart/items", {"product": "arc-desk-lamp", "quantity": 1}, actor="buyer")
    bag = call("GET", "shop/cart", actor="buyer")
    item = rows(bag)[0]
    call("PATCH", f"shop/cart/items/{item['id']}", {"quantity": 2}, actor="buyer")
    call("DELETE", f"shop/cart/items/{item['id']}", actor="buyer")
    transfer = {"to_user_id": member, "amount": "100", "reference": "qa-" + uuid4().hex}
    first = call("POST", "wallet/transfers", transfer)
    repeated = call("POST", "wallet/transfers", transfer)
    assert first == repeated, "Idempotent transfer changed its response"

    # Dedicated QA conversation: customer messages, operator workflow and
    # privacy boundaries are checked against the same persisted thread.
    ticket = call(
        "POST", "support", {"subject": "QA HTTP lifecycle", "body": "Verify support flow"}
    )
    tid = str(ticket["id"])
    path = "support/" + tid
    call("GET", path, actor="member", expected=(404, 403))
    call("POST", path + "/claim", {}, actor="agent")
    call("POST", path + "/assign", {"agent": agent}, actor="agent")
    call("POST", path + "/priority", {"priority": "high"}, actor="agent")
    tags = rows(call("GET", "support/tags", actor="agent"))
    call("POST", path + "/tags", {"tags": [tags[0]["slug"]] if tags else []}, actor="agent")
    call("POST", path + "/notes", {"body": "QA operator-only note"}, actor="agent")
    message = call("POST", path + "/messages", {"body": "QA editable reply"})
    mid = str(message["id"])
    call("PATCH", "support/messages/" + mid, {"body": "QA edited reply"})
    call("DELETE", "support/messages/" + mid)
    for action in ("read", "unread", "typing", "close"):
        call("POST", path + "/" + action, {})
    call("POST", path + "/rating", {"score": 5, "comment": "QA lifecycle verified"})
    call("POST", path + "/reopen", {})
    call("POST", path + "/status", {"status": "resolved"}, actor="agent")
    call("POST", path + "/participants", {"account": member, "role": "observer"}, actor="agent")
    call("GET", path, actor="member")
    group = call("POST", "support/groups", {"name": "QA private room", "members": [member, agent]})
    gid = str(group["id"])
    call("GET", "support/" + gid, actor="member")
    call("POST", f"support/{gid}/leave", {}, actor="member")
    call(
        "POST",
        f"support/{gid}/participants",
        {"account": member, "role": "member"},
        expected=(403,),
    )
    call(
        "POST",
        f"support/{gid}/participants",
        {"account": member, "role": "member"},
        actor="agent",
        expected=(404,),
    )

    # Drafts stay hidden; detail routes are read from real catalogue identifiers.
    for collection, field, detail in (
        ("shop/categories", "slug", "shop/categories/{}"),
        ("shop/sellers", "slug", "shop/sellers/{}"),
        ("shop/collections", "slug", "shop/collections/{}"),
        ("shop/orders", "number", "shop/orders/{}"),
        ("wallet/entries", "id", "wallet/entries/{}"),
        ("wallet/methods", "code", "wallet/methods/{}"),
        ("auth/token/sessions", "id", "auth/token/sessions/{}"),
    ):
        items = rows(call("GET", collection))
        if "token/sessions" in collection:
            continue  # Session deletion is checked in the isolated transport suite.
        for item in items[:2]:
            call("GET", detail.format(item[field]))
    for product in rows(call("GET", "shop/products")):
        slug = product["slug"]
        for suffix in ("", "/reviews", "/related"):
            call("GET", "shop/products/" + slug + suffix)
    for page in rows(call("GET", "cms/pages")):
        call("GET", "cms/pages/" + page["id"])


if __name__ == "__main__":
    try:
        run()
    finally:
        target = Path(__file__).resolve().parents[1] / "docs/live-http-results.json"
        target.write_text(json.dumps({"base": BASE, "checks": results}, indent=2) + "\n")
        print(f"{sum(r['passed'] for r in results)}/{len(results)} HTTP checks passed; {target}")
