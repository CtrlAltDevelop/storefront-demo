# Browser visual review

Reviewed on 2026-12-01 in the running Flutter Web build. Desktop review used a
1280 × 800 viewport; phone review used 390 × 844. This is a browser viewport
review, not a claim of testing on physical iOS and Android devices.

## Pages and journeys

Both viewport sizes were used to inspect the storefront, product page, empty and
populated basket, checkout delivery/review/payment, account overview, order list,
order detail, delivery addresses, wishlist, club, wallet, updates and customer
care. Dialogs included address editing, invoice display, deposit request and
private group creation. Community conversation and composer were also inspected.

All fifteen workspace sections were opened on desktop and phone: Content, Files,
Security, Social accounts, Wallet tools, Community, Rewards, Notifications,
Webhooks, Feature flags, Audit, Shop management, System, Live connections and
GraphQL. The published field-guide content was opened in both layouts. Workspace
review covers the section views and representative forms, not an individual
browser execution of every published REST operation.

A local demo purchase was completed through the browser as the seeded shopper:
product → basket → delivery → order review → wallet payment → paid confirmation.
The displayed delivery/review/payment indicator follows the server-confirmed
order state. Only seeded demo funds were used. No external payment was made.

## Corrections from observed issues

- Desktop account navigation remains available while long histories scroll.
  Changing sections starts the new content at its top.
- Phone navigation shows the current section in a labelled selector; active
  sections no longer disappear outside a horizontal chip strip.
- Club and wallet have dedicated introductions instead of two stacked heroes.
  Club level cards, profile shortcuts and wishlist cards adapt to available width.
- Wallet totals scale down rather than breaking the currency onto another line.
  Settled, incoming and reserved amounts have distinct summary cards. Ledger
  descriptions and amounts no longer compete inside narrow trailing list tiles.
- Checkout uses delivery/details and summary columns on desktop, stacked panels
  on phones, and a state-aware three-step indicator.
- Order cards separate reference, state, date and total. Machine identifiers no
  longer use large display typography in order summaries.
- Destructive/secondary actions have quieter styling. File and channel actions
  sit below their labels, leaving names readable on phones. Group fields,
  boolean fields and GraphQL actions have consistent spacing.
- Dialog submission errors remain inside the dialog and omit the technical
  `FormatException` prefix. Previously a root snackbar appeared behind the modal
  barrier, as observed with an invalid deposit amount.
- Signed-out account/bag entry screens use a bounded introduction card. Sign-in
  alternatives sit with the form content so the footer keeps a clear pair of
  cancel/submit actions. Alternative method and account-action controls have
  labels and spacing.
- Conditional workspace views no longer reuse directory data as an API
  contract. This caused false “No operations published” screens after switching
  away from Community. The contract is loaded once per workspace and its view
  has a distinct identity. Regression tests exercise the switch at 390 and 1280
  logical pixels, with the actual test view size explicitly set.

Validation: 14 Flutter tests pass, static analysis is clean and the web build
completes. This includes regressions for conditional workspace state reuse and
modal error visibility. The demo remains connected to the running backend.

## Boundaries

OAuth provider and hosted gateway roundtrips still require the previously
documented sandbox configuration. Their local forms were inspected; external
provider pages are not covered by this visual review. Django operator pages
remain package-owned and are separate from the Flutter storefront design.

## Final capability pass — 2026-12-01

Reviewed all 20 dedicated workspace sections on desktop and a 390 × 844 phone
viewport. Security devices, social readiness, reward levels, audit filters,
finance review queue, order desk, live support queues, content studio and review
moderation now use domain screens. Operator and shopper switches invalidate
private view state. Mobile selectors and action groups wrap inside bounded cards.

Browser actions verified catalogue filtering (Electronics: three products),
collection/seller navigation, notification unread count updates, order processing,
support assignment, CMS signed preview and publish/unpublish restoration, current
session identity, service probes and GraphQL execution. Complex model editors
remain native Django pages. External provider pages remain outside this review.
The final CMS navigation fix clears metadata on disposal and ignores late loads.
Current automated evidence: 30 Flutter tests and 3,022 backend tests pass.

Final browser verification also confirmed direct `/stories/about-the-edit`
navigation and reload, return to the storefront with cleared metadata, all four
added account sections and the complete profile dialog. The native operator
login and Featherbook product editor opened successfully with editable category,
brand, publication, pricing, stock, image, variant, attribute and seller-offer
sections. No native catalogue data was changed. Browser console inspection
reported no captured errors on the reviewed storefront tab.
