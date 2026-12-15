# Django Ninja Starter: Package Guide

## What the package is

`django-ninja-starter` is a Python project generator published on PyPI. It creates a Django project that uses Django Ninja; it is not a runtime library that the generated project imports on every request. This demo was generated with the published `2.2.1` CLI using:

```bash
uv tool install django-ninja-starter
django-ninja-starter storefront-demo --directory ./backend
```

The generated `backend/pyproject.toml` owns runtime dependencies such as Django, Django Ninja, GraphQL, gRPC, JWT, and the optional feature integrations. The generator itself is not added as a backend runtime dependency.

## Package capabilities

The generated backend includes the following groups. The package's detailed, route-by-route reference is in [`backend/docs/README.md`](../backend/docs/README.md).

| Group | Package capabilities | Demo setting |
| --- | --- | --- |
| Foundation | Environment-specific settings, health checks, versioned APIs, response envelope, OpenAPI, admin, migrations, tests, linting, and typing | Always present |
| Accounts | User model, profile, account endpoints, and admin | Always present |
| Login methods | Password, email code, SMS code, magic link | All four enabled |
| Second factors | TOTP, SMS, email, recovery codes | All four enabled |
| Token storage | Sliding, server-side session, rotating refresh-token families | All tables installed; rotation issues demo credentials |
| Social login | Google, Apple, Microsoft, GitHub | Routes enabled; credentials are local placeholders |
| Shop | Catalogue, category attributes, products and variants, multiple sellers, discounts, search, merchandising, reviews, likes, baskets, addresses, shipping, coupons, checkout, orders, invoices, payments | Enabled and connected to Flutter storefront |
| CMS | Pages, sections, typed/translatable fields, menus, publishing, preview links, editor admin | Enabled |
| Notifications | Stored feed, read state, REST/GraphQL/gRPC, WebSocket delivery | Enabled; in-memory broker for local demo |
| Support | Tickets as conversations, staff notes, attachments, queues, chat and WebSockets | Enabled |
| Wallet | Balances derived from ledger entries, payment methods, deposits, withdrawals, transfers and gateways | Enabled; no real gateway credentials |
| Clubs | Memberships, missions, awards, leaderboard, events | Enabled |
| Files | Upload/download endpoints over supported transports | Enabled; local filesystem storage |
| Webhooks | Endpoint registration, delivery attempts, retries and signatures | Enabled; deliveries need an external worker/command |
| Feature flags | Global flags, account overrides and percentage rollout | Enabled |

## Configuration decisions

Every decision is repeated beside its variable in [`backend/.env.example`](../backend/.env.example). The local `backend/.env` carries the same demo choices with fake values.

### OAuth token storage and the active login token

The package supports `DJANGO_OAUTH_MODE=none`, `sliding`, `session`, `rotation`, or `all`.

- `none` installs no OAuth token-storage tables.
- `sliding` stores a single opaque token with an advancing idle expiry.
- `session` stores device sessions and access tokens.
- `rotation` stores access/refresh tokens and token-family reuse events.
- `all` installs the shared OAuth core and all three mode-specific model sets.

This demo chooses `DJANGO_OAUTH_MODE=all` so the schema and admin expose every token-storage option. Login still issues one mode at a time: `DJANGO_AUTH_TOKEN_MODE` can be `sliding`, `session`, `rotation`, or `none`. The demo chooses `rotation` because it provides a working bearer-token and refresh flow. Changing the active mode changes token behavior; it does not switch the stored token type of existing credentials.

### Login and second-factor choices

`DJANGO_AUTH_METHODS` accepts any subset of `password`, `email_code`, `sms_code`, and `magic_link`. The demo enables all four. `DJANGO_AUTH_SECOND_FACTORS` accepts any subset of `totp`, `sms`, `email`, and `recovery`; all four are enabled. SMS and email use the package LocMem delivery adapters in local development. The DEBUG-only storefront inbox exposes their generated verification messages, so the complete local flow needs no carrier account. Alternatives include console delivery, Django email delivery and custom provider adapters.

### Social providers

`DJANGO_OAUTH_PROVIDERS` accepts `google`, `apple`, `microsoft`, and `github`; the demo enables all four. The local `.env` contains fake IDs/secrets only. The provider routes and screens can be inspected, but a real OAuth round trip requires credentials and redirect URLs registered with that provider.

### Feature applications

Each of `DJANGO_CMS_ENABLED`, `DJANGO_NOTIFICATIONS_ENABLED`, `DJANGO_SHOP_ENABLED`, `DJANGO_SUPPORT_ENABLED`, `DJANGO_WALLET_ENABLED`, `DJANGO_CLUB_ENABLED`, `DJANGO_FILES_ENABLED`, `DJANGO_FLAGS_ENABLED`, and `DJANGO_WEBHOOKS_ENABLED` is an independent switch. All are `true` in this showcase, so their tables, admin entries, and API routes are installed after migrations.

### Payment and transports

`DJANGO_SHOP_PAYMENT_PROVIDER` supports `wallet` or `manual`. The demo selects `wallet` so customers can pay the server-confirmed order total using their demo balance. Payment, stock settlement, and club events follow the package services. The `manual` alternative requires staff payment confirmation in Django admin. The seeded shopper receives demo credit; deposit requests from the storefront remain pending until an operator or real provider confirms them. New signups automatically join `the-edit-club`, retaining the package membership and event rules. REST and GraphQL are served by Django; gRPC is enabled on its own port. Shop and other enabled apps publish the transports they support. Notifications and support additionally expose WebSockets.

### Currency display

The package stores shop and wallet amounts in the configured ISO currency. This demo stores `IRR`; the storefront formats amounts as toman by dividing the API value by ten. The conversion is display-only, and API requests continue to use the package's IRR values.

## Boundaries of a local demo

- Fake provider keys cannot authenticate with Google, Apple, Microsoft, or GitHub.
- Fake payment secrets do not move real money. Hosted gateway credentials must be supplied separately.
- In-memory challenge and notification brokers are appropriate for a single local process, not multi-worker deployment.
- The shopping/account pages call the package REST APIs. Store tools supplies dedicated domain screens for the additional capabilities, a CMS reader, a file library, notifications, and operator desks. Complex editorial and configuration records open the package’s model-aware operator editor. WebSocket and GraphQL inspectors are supplementary developer tools. See feature-parity.md for the complete UI map. gRPC serves the same feature services on its own port; Flutter Web uses REST/WS rather than pretending a browser can open a native gRPC connection.
- Do not deploy the supplied `.env` or its development keys.

See [sandbox setup](sandbox-setup.md) for the remaining external credential and callback requirements.
