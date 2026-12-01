# Verification results

Run date: 2026-12-01. Target: the local seeded SQLite demo.

## Results

- Backend: 3,016 passed, 2 skipped. The skipped wallet concurrency tests require
  a database with row-level locks; SQLite cannot exercise that guarantee.
- Flutter: 11 passed, static analysis clean, production web build successful.
- Running demo: 154 HTTP assertions passed, including expected access refusals.
- Combined HTTP operation evidence: 179 of 182 published operations returned a
  successful response in asserted package tests and/or live demo checks.
- The remaining successful-response gaps are Apple, Microsoft and GitHub OAuth
  callbacks. Their invalid-request refusals are tested. A successful mocked Google
  callback is package-test evidence, not a real Google provider roundtrip.

The backend suite includes REST, GraphQL, real temporary gRPC servers and socket
tests. External provider responses inside isolated tests may be simulated.
The matrix does not mean that all 182 operations were individually driven through
the browser. Browser checks covered the running storefront, workspace navigation,
community conversation, wallet tools, webhook history and nullable flag controls;
widget tests verify the changed form submission payloads.

## Defects corrected

The isolated test settings no longer load the retail demo's `.env`. Previously,
the demo's IRR currency and deployment choices contaminated USD test fixtures.
The locale-selection test now uses distinct English fixture text for its second
locale, preserving the selection assertion. Generated route documentation was
refreshed to include the demo adapters.

Workspace forms now resolve `allOf` enum references and retain defaults. Nullable
body fields have an explicit clear-value checkbox, so clearing flag overrides or
unassigning a ticket sends JSON `null` rather than omitting the field or sending
`false`. Regression tests assert both behaviours.

## Reproduce

With the demo services running:

```sh
cd backend
PYTHONPATH=../scripts uv run pytest -p http_coverage_plugin -q --disable-warnings
cd ..
python3 scripts/verify_live.py
python3 scripts/verification_report.py
cd app
flutter analyze
flutter test
flutter build web
```

`verify_live.py` accepts only its hardcoded local target. It creates labelled QA
conversations, an isolated buyer and small demo transfers; it restores the previous
default address and removes its temporary address and flag. Repeating an identical
transfer is asserted to return the original result. It honours rate limiting;
repeated runs can hit the package's account-level login attempt budget. Allow that
window to expire before another run. No throttle protection is disabled.

Evidence is recorded without credentials or request bodies in
`live-http-results.json`, `package-http-coverage.json` and
`verification-matrix.json`. The full suite runs against a separate test database;
the running demo database was not flushed again.

## External dependencies

Real Google/Apple/Microsoft/GitHub sign-in and hosted payment completion still
require configured sandbox credentials, registered callback URLs and provider
availability. Real S3, SMTP/SMS delivery and Redis multi-process fanout also require
their respective deployments. The selected local demo uses filesystem storage,
captured delivery adapters and a single ASGI process. No external success is
inferred from a local mock or from a redirect URL being generated.
