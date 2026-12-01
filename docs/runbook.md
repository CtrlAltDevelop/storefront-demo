# Local Runbook

## Setup

The backend was generated with the published `django-ninja-starter` CLI. Its own docs are under `backend/docs/`.

```bash
cd backend
uv sync --extra dev
cp .env.example .env
uv run python manage.py check
uv run python manage.py migrate
uv run python manage.py seed_demo
```

The repository includes a local `.env` with fake demo-only secrets. Keep it untracked. Copy the example only if you want to reset the local configuration.

## Start the services

Terminal 1:

```bash
cd backend
DJANGO_SETTINGS_MODULE=config.settings.development uv run uvicorn config.asgi:application --app-dir src --port 8000
```

Terminal 2:

```bash
cd app
flutter pub get
flutter run -d web-server --web-port 5173
```

The local CORS allowlist and WebSocket origin list include the Flutter dev server.

## Useful URLs

- Flutter Web: <http://localhost:5173>
- REST/OpenAPI UI: <http://localhost:8000/api/docs>
- ReDoc: <http://localhost:8000/api/redoc>
- GraphQL: <http://localhost:8000/graphql>
- Admin: <http://localhost:8000/admin/>
- Health: <http://localhost:8000/api/health/live>

## Demo account

The repeatable seed command creates `shopper@example.test` and the staff account `agent@example.test`, both with password `demo-pass-123`. It also creates sample records for all enabled apps, including orders, CMS pages, notifications, support messages and attachments, wallet methods/currencies/networks/fees, itemized ledger charges and an illustrative exchange rate, club progress, a local stored file, flags, a pending webhook, and audit history. The data and accounts are only for local exploration. Change or remove them before using the database for anything else.

## Enabled package features

The demo turns on every feature app in `.env`: CMS, notifications, support, shop, wallet, clubs, files, feature flags, and webhooks. It also enables all login methods, second factors, social-provider routes, and all OAuth token-storage tables. Read [the package guide](package-guide.md) for mode choices, limitations, and external credential requirements.

## Troubleshooting

- If Flutter shows its fallback catalogue and an API connection warning, confirm Django is serving on port 8000.
- If the browser reports a CORS error, check `CORS_ALLOWED_ORIGINS` in `backend/src/config/settings/base.py` and use `localhost` consistently in both URLs.
- If GraphQL or gRPC settings change, rerun `manage.py check` before serving.
- If package features are missing after a configuration change, re-run migrations with the same `.env` flags that will be used at runtime.


## Storefront walkthrough

1. Open a product and choose a variant where offered. The price follows the selected variant/seller; unavailable options cannot be selected.
2. Add it to the bag. Sign in with the seeded shopper, or create an account. The bag belongs to the API account and survives reloads.
3. Increase/decrease quantities or remove a line. Continue to checkout.
4. Select an existing address or create/edit one; select standard or express delivery. Apply `WELCOME` to preview a coupon.
5. Create the order. The server validates current stock and prices, reserves inventory and issues an invoice. This does not yet charge the wallet.
6. Review the final total, then pay using the wallet. The seeded shopper starts with 500,000,000 IRR of fictitious demo credit. Payment debits the authoritative order total and updates club XP from package signals. An unpaid order can instead be cancelled.
7. Open My account → Orders to revisit the order, invoice, address snapshot and status history. Club shows the level ladder, mission progress and XP awards.
8. My account also exposes editable profiles, saved addresses/default selection, wishlists, wallet activity/deposit requests, read notifications and support conversations.

New signups join `the-edit-club` automatically. They start without wallet funds; their deposit requests require operator confirmation in Django admin or a configured provider. The demo shopper's seeded credit allows the complete payment journey without moving real money. Review rewards follow publication/moderation, not merely submitting a review.

The local preview can be served without stale browser caching:

```bash
cd app
flutter build web
cd ..
python3 scripts/serve_web.py
```

The Flutter client stores the bearer/refresh pair in local browser storage for this demo, shares concurrent refreshes, and revokes the token family on sign-out. See `backend/docs/oauth/rotation.md` for the package's token behavior and the package guide for other modes.


## Package workspace and operators

Open the header grid menu → **Store tools & integrations**. Its 20 sections
provide dedicated content, files, security, social accounts, wallet, community,
rewards, notification, webhook, flag, audit, discovery and operator workflows.
Catalogue and content studios show live records with preview/publication actions;
complex configuration opens the package's model-aware Django editor. GraphQL and
WebSocket inspectors supplement real account/conversation flows; they are not
substitutes for domain UI. See [feature parity](feature-parity.md).

- `shopper@example.test`: shopping, rewards, files, private conversations.
- `member@example.test`: another real member for groups, direct messages and leaderboard examples.
- `agent@example.test`: local superuser for moderation, approvals, flags, audit and editor screens.

All three use `demo-pass-123`. The operator console requires its own Django
session login, using the same operator credentials. It performs the package's
privileged catalogue edits, CMS publishing/preview, wallet settlement and XP grants.

The security workspace has an explicitly local-only inbox for real package email
and SMS challenges. `STOREFRONT_DEMO_INBOX=true` and `DEBUG=True` are both required;
the inbox and local social relay return 404 otherwise. The configured package
LocMem delivery backends keep messages in the running ASGI process. A restart
clears them, just as it clears local in-memory challenge state.

Start all local services after building the web app:

```bash
python3 scripts/run_demo.py
```

This starts only missing service ports, leaves existing processes alone, and
starts the outgoing webhook worker. Stop the worker launched by this script
before starting another copy. gRPC uses port 50051. WebSockets require the ASGI
server, which is why the old WSGI development command is no longer the run command.

## Reset local data deliberately

```bash
cd backend
uv run python manage.py flush --no-input
uv run python manage.py seed_demo
```

The seed covers every enabled feature app with representative records, including
published/draft/future CMS pages, typed multilingual content, nested and multiple
fields, all order lifecycle statuses, backorders and refurbished offers, support
rooms, private groups and direct chat, percentage/off flags, itemized wallet fees
and actual archive checkpoints. It does not fabricate usable OAuth provider
credentials or settled external payments. Restart services after a reset so
in-memory sign-in challenges do not outlive their database accounts.

## Dedicated integration workflows

The workspace supplies dedicated community channel/group/direct-message screens,
a wallet fee-preview and transfer/withdrawal form, and webhook endpoint/history/
secret management. Transfers retain their idempotency reference when the same
form is submitted again; choose Start another request for a new movement.
Conversation screens expose attachments, own-message edits/retraction, room
leaving, desk closure/reopening, staff notes and post-resolution ratings.

`docs/api-coverage.json` records the published REST operations and their UI
reachability. It is not a claim that every external provider was tested live.
Local HTTP checks covered code/link sign-in, TOTP, content, files, flags, audit,
community, wallet movements, purchases, rewards and webhook queueing. Both
WebSocket streams were checked with authenticated commands. Provider sandbox
completion still needs the actual credentials and registered callback URLs.

See [verification.md](verification.md) for the latest reproducible test results,
operation-level evidence and the explicit limits of local verification.
