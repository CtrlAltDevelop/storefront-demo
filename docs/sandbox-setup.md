# Sandbox connection checklist

The storefront implements the provider start/callback/exchange and hosted-wallet
redirect flows. Credentials below must belong to provider sandbox/development
applications. Values are never returned by the storefront or printed by its checks.

## Social providers

Use the existing variable blocks in `backend/.env`:

- Google: `GOOGLE_OAUTH_CLIENT_ID`, `GOOGLE_OAUTH_CLIENT_SECRET`, `GOOGLE_OAUTH_REDIRECT_URI`.
- GitHub: `GITHUB_OAUTH_CLIENT_ID`, `GITHUB_OAUTH_CLIENT_SECRET`, `GITHUB_OAUTH_REDIRECT_URI`.
- Microsoft: the `MICROSOFT_OAUTH_*` client, tenant and redirect settings.
- Apple: the `APPLE_OAUTH_*` service/client, signing-key and redirect settings.

Register the exact API callback, for example
`http://localhost:8000/api/v1/oauth/google/callback`. Providers that require HTTPS,
particularly Apple, need a valid HTTPS development host and registered callback;
a local HTTP value cannot meet that provider requirement.

Start sign-in from Store tools → Social accounts. The popup preserves the
package's state/binding-cookie flow. Its `next` destination is the local backend
`/demo/social-return` relay. That page performs the package's CSRF-protected
session-to-token exchange and sends the result to its opener. The frontend checks
the backend origin and popup identity; no access/refresh token is put into a URL.
The relay accepts only the two explicitly allowed local frontend origins.

## Wallet gateways

Fill the matching `DJANGO_WALLET_*` provider block already documented in
`backend/.env.example`. Enable its sandbox option where the provider implements
one. The operator must configure an enabled PaymentMethod with the same code as
the gateway, permitted deposit currency and limits.

A hosted deposit returns an authoritative pending entry plus a redirect. The
workspace's **Continue to payment provider** action handles GET redirects and
POST form redirects. The package verifies the provider result server-to-server
at its callback before changing the balance. A browser return is never treated
as payment proof. Set `DJANGO_WALLET_GATEWAY_RETURN_URL` to the desired storefront
landing URL; the callback includes the entry ID and status for later inspection.

Restart the ASGI, gRPC and delivery-worker processes after changing `.env`.
External completion cannot be verified while demo placeholder values remain.
