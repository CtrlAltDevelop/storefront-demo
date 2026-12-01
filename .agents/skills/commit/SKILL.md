---
name: commit
description: Commit the Storefront Demo working tree as separate logical Conventional Commits after reviewing every diff. Use when the user explicitly asks to commit.
---

# Commit

## Format

```text
<type>(<scope>): <subject>
```

Use a concise imperative subject. Suggested types: `feat`, `fix`, `refactor`, `style`, `test`, `docs`, `build`, `ci`, `chore`, `perf`, `revert`.

Examples:

- `feat(store): connect product listing to the Shop API`
- `docs(package): explain token mode choices`
- `build(backend): enable all demo feature apps`

## Rules

- Commit only when the user asks. Never push unless asked.
- Split unrelated changes into separate logical commits.
- Do not add `Co-Authored-By` or other attribution lines.
- Read every diff, including pre-existing changes, before committing.
- Never commit `.env`, provider credentials, payment keys, `.venv`, build output, or generated caches.

## Steps

1. Review `git status --short` and `git diff`.
2. Inspect all changed files and exclude accidental or secret material.
3. Run only the checks appropriate to the requested change.
4. Stage explicit paths and commit each logical change separately.
5. Report commit IDs and any remaining uncommitted paths.
