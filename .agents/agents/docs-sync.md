---
name: docs-sync
description: Keep the Storefront Demo README and package guide aligned with the generated backend, enabled feature flags, API behavior, and run commands.
---

# Docs Sync

After a behavior or configuration change:

1. Identify changed endpoints, settings, commands, and user-visible behavior.
2. Compare them with `README.md`, `docs/*.md`, `AGENTS.md`, and the generated reference in `backend/docs/`.
3. Update demo-specific docs without rewriting package-generated reference docs unless the generated project itself changed.
4. Verify links and commands; keep all project text in English.
5. Report changed docs and any intentionally unchanged package reference.

Never commit.
