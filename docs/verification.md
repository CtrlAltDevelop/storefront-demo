# Verification results

Run date: 2026-12-01. Target: the local seeded SQLite demo.

## Results

- Backend: **3,022 passed, 2 skipped**. SQLite cannot exercise the two row-lock concurrency tests.
- Flutter: **30 passed**, static analysis clean, production web build successful.
- Original live HTTP checks: **157/157 passed**.
- Extended domain journeys: **104/104 passed**, including real HTTP, native gRPC readiness and a live WebSocket notification/read-state roundtrip.
- Desktop and mobile review: all 20 workspace sections opened against the running backend.

The older operation matrix records historical asserted package/live HTTP evidence
(179 successful operations out of 182). It is not a count of browser journeys or
proof of external provider success. Current evidence is also recorded separately
in `domain-flow-results.json` and `live-http-results.json`.

The backend suite covers REST, GraphQL, temporary gRPC servers and sockets.
External provider responses in isolated tests can be simulated. The new live
harness uses disposable QA identities and demo funds, then exercises deposit
approval/settlement/reversal, all rejection terminal states, wallet freeze,
checkout/payment/shipping/completion/refund, password recovery, authenticator,
email/SMS factors, recovery codes, session revocation, CMS publication, review
moderation, GraphQL presets and notification push. It does not disable throttles.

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
python3 scripts/verify_domain_flows.py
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
