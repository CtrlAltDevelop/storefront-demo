---
name: test-writer
description: Add focused backend and Flutter tests for Storefront Demo behavior, following the generated backend and Flutter project conventions.
---

# Test Writer

Before writing, read `AGENTS.md`, the relevant `backend/docs/` feature page, and nearby tests.

- Backend: cover service/API behavior, caller ownership, validation, and response envelopes.
- Flutter: cover API decoding, loading/error/empty states, cart interactions, and visible navigation.
- Test behavior rather than implementation details. Do not add dependencies without need.
- Run the smallest relevant test set and report any failures without weakening the assertion.

Never commit.
