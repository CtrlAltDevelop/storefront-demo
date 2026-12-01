"""Optional pytest transport inventory; records route templates, never payloads.

From backend: PYTHONPATH=../scripts uv run pytest -p http_coverage_plugin -q
HTTP coverage complements assertions in the existing tests; a successful status
alone does not establish that a whole browser journey has been verified.
"""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
inventory = json.loads((ROOT / "docs/api-coverage.json").read_text())["operations"]
patterns = [
    (op["method"], op["path"], re.compile("^" + re.sub(r"\{[^}]+\}", "[^/]+", op["path"]) + "$"))
    for op in inventory
]
seen = {}


def record(response):
    request = response.request
    path = request.get("PATH_INFO", "")
    method = request.get("REQUEST_METHOD", "GET")
    for verb, template, pattern in patterns:
        if method == verb and pattern.fullmatch(path):
            seen.setdefault((verb, template), set()).add(response.status_code)
            break
    return response


def pytest_configure(config):
    from django.test import AsyncClient, Client

    original = Client.request
    original_async = AsyncClient.request

    def request(self, **kwargs):
        return record(original(self, **kwargs))

    async def async_request(self, **kwargs):
        return record(await original_async(self, **kwargs))

    Client.request = request
    AsyncClient.request = async_request


def pytest_sessionfinish(session, exitstatus):
    operations = []
    for method, path, _ in patterns:
        statuses = sorted(seen.get((method, path), set()))
        operations.append(
            {
                "method": method,
                "path": path,
                "statuses": statuses,
                "successful_response": any(200 <= s < 400 for s in statuses),
            }
        )
    (ROOT / "docs/package-http-coverage.json").write_text(
        json.dumps(
            {
                "source": "Django test client responses from the complete package test suite",
                "exit_status": exitstatus,
                "operations": operations,
            },
            indent=2,
        )
        + "\n"
    )
