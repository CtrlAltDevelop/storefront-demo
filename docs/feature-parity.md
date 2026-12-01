# Package capability coverage

Verified locally on 2026-12-01 against the generated django-ninja-starter 2.2.1
backend. Every screen reads or mutates the running package services. The Django
editor is the package's model-aware operator UI, with its own session login;
it is intentionally retained for complex configuration instead of an API form.

| Capability | Usable surface and flow |
| --- | --- |
| Catalogue | Search, categories, inherited attribute filters, price/rating/stock/sale filters, sorting and pagination; product detail, options, stock and seller offers |
| Discovery | Brands, sellers, collections and named listings with product navigation |
| Cart and checkout | Basket edits, addresses, delivery/payment selection, coupons, wallet payment, order receipts and customer cancellation |
| Order operations | Search/filter orders; settle, process, tracking/shipping, completion, cancellation and refund through package services |
| Catalogue editing | Live product studio and product preview; exact native product/variant/attribute/offer editors; brand/seller/collection/discount/shipping/payment configuration |
| Reviews | Product submission, own review history/withdrawal, operator moderation with rating recomputation |
| Authentication | Password, email code, magic link, SMS; recovery/reset, password change, session list/current device, refresh and revocation |
| Two-factor security | Authenticator/email/SMS enrollment and confirmation, challenge login, recovery codes and factor removal |
| Social identities | Four provider entry points, account linkage and configuration readiness; popup callback relay |
| Profile | Avatar, biography, locale, timezone, birth date, marketing preferences and account details |
| Wallet | Balance, deposit/withdrawal/transfer, receipts/status filters/cancellation, checkpoints and published exchange calculator |
| Online deposits | Offered gateway/method selection, fee quote, idempotent request, provider continuation and authoritative return receipt |
| Finance operations | Review queue, approve/reject/settle/fail/expire/reverse, wallet freeze/unfreeze/close and reasoned adjustments |
| Clubs and XP | Membership/join, levels, leaderboard, missions/rewards; native mission/ladder/membership/XP-grant editors and immutable award ledger |
| Community | Channels, groups, direct conversations, messages/replies, editing/retraction, attachments, read state and live typing/updates |
| Support | Customer ticket/chat, operator queues/assignment/status/priority/tags, saved replies, participants, SLA information and customer rating |
| Notifications | Live updates, unread count, read/unread, dismiss/restore and mark all read |
| CMS | Menu navigation, translated field/section rendering, published story routes, signed draft preview, publish/unpublish, scheduling and native translated/shared-section editor |
| SEO | Package-resolved metadata/social tags/JSON-LD in the browser; sitemap and robots endpoints. Hosting must provide a story-route SPA fallback; this is not server-rendered HTML SEO |
| Files | Upload/library/detail, rename, folder/share operations and conversation attachments using the configured storage adapter |
| Webhooks | Endpoint management, deliveries/history and retry using package permission checks |
| Feature flags | Global state, zero/nullable rollout, per-user override/clear, evaluated account state and visible conditional collection experience |
| Audit | Actor/model/object/date filtering, paginated changes and event detail |
| Infrastructure | API/database health and actual native gRPC readiness; REST and GraphQL use the same feature services; live WebSocket journeys plus optional inspectors |

## Verification

- Backend suite: 3,022 passed; two SQLite row-lock tests skipped.
- Flutter: 30 tests passed; analyzer clean; release web build successful.
- Live checks: 157 original assertions plus 104 extended domain checks passed.
- All 20 workspace sections were opened on desktop and at 390 × 844; actual
  filtering, session identity, notification read state, order processing, support
  assignment, CMS preview/publication and GraphQL execution were exercised.
- Reports: [verification](verification.md), [domain evidence](domain-flow-results.json),
  [HTTP evidence](live-http-results.json), [visual review](visual-review.md).

## Configuration boundaries

Actual Google/Apple/Microsoft/GitHub success and hosted gateway completion remain
unverified until real sandbox credentials and provider callback registrations are
supplied. Readiness UI reports the missing setup; mocked package tests and a
constructed redirect are not represented as external success. Local email/SMS
messages use the opt-in demo inbox; storage uses the filesystem. SMTP/SMS, S3 and
Redis fanout deployments are documented alternatives, not locally exercised
external services. gRPC runs natively on the backend; Flutter Web uses REST/WS.

Rental, installments and Notes are excluded by the requested scope. No fresh
full-database reset was performed during this completion pass. QA data uses
explicitly disposable local accounts and funds. Operator demo adapters require
DEBUG, the local opt-in and server-side staff/model permissions.
