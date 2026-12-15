# Storefront Demo Agent Instructions

## Purpose

This project demonstrates the published `django-ninja-starter` generator with a Flutter Web storefront. Backend package behavior should remain owned by the generated Django project; add demo-specific code only where it connects or showcases that behavior.

## Layout

- `backend/` is generated from the PyPI package. Its `docs/` directory is the package's canonical feature reference.
- `app/` contains the Flutter Web showcase.
- `docs/` documents this demo and records configuration choices.
- `.agents/skills/commit/SKILL.md` contains the project commit workflow.

## Working rules

1. Read the relevant generated package docs before changing a backend feature. They describe its routes, data model, configuration, and supported transports.
2. Prefer `codebase-memory-mcp` graph tools for code discovery. If this generated backend is not indexed, run `index_repository` before using graph queries.
3. Keep the storefront connected to real API responses. Use mock data only as a clearly labeled fallback when the API is unavailable.
4. Keep credentials and `.env` local. `.env.example` may contain only explicit demo placeholders.
5. Document configuration choices next to environment variables and in `docs/package-guide.md`, including alternatives and why this demo selected one.
6. Keep all project files, UI strings, and code comments in English.
7. Do not copy TaskForge-specific phase workflow or design-system constraints into this project.

## Commands

- Backend setup: `cd backend && uv sync --extra dev`
- Backend check: `cd backend && uv run python manage.py check`
- Apply migrations: `cd backend && uv run python manage.py migrate`
- Seed demo data: `cd backend && uv run python manage.py seed_demo`
- Backend tests: `cd backend && uv run pytest`
- Flutter analysis: `cd app && flutter analyze`
- Flutter tests: `cd app && flutter test`
- Run backend: `cd backend && uv run python manage.py runserver 8000`
- Run web app: `cd app && flutter run -d web-server --web-port 5173`

## Commits

Commit only when the user asks. Use separate logical commits if a commit is requested. Never add attribution trailers. Never commit directly on `main`; use `develop` or a feature branch.
