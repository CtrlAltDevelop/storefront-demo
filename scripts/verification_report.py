"""Combine response evidence without confusing it with browser E2E coverage."""

import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "docs"
operations = json.loads((root / "package-http-coverage.json").read_text())["operations"]
live = json.loads((root / "live-http-results.json").read_text())["checks"]
for operation in operations:
    pattern = "^" + re.sub(r"\{[^}]+\}", "[^/]+", operation["path"]) + "$"
    operation["live_statuses"] = sorted(
        {
            row["status"]
            for row in live
            if row["method"] == operation["method"] and re.fullmatch(pattern, row["path"])
        }
    )
    operation["verified_success"] = operation["successful_response"] or any(
        200 <= status < 400 for status in operation["live_statuses"]
    )
(root / "verification-matrix.json").write_text(
    json.dumps(
        {
            "scope": "Successful HTTP responses in asserted package tests or live demo checks; "
            "not exhaustive browser journey coverage or external-provider verification",
            "operations": operations,
        },
        indent=2,
    )
    + "\n"
)
print(f"{sum(o['verified_success'] for o in operations)}/{len(operations)} successful operations")
