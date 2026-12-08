#!/usr/bin/env bash
# Mechanical verification gate for Python projects: types, lint/format, tests.
# Copy into a repo (e.g. as scripts/check.sh or wired to `make check`) and run
# it as the single command that proves a change is done.
# Everything runs through `uv run` so the locked project environment is used.
# Usage: check.sh [extra pytest args...]
set -euo pipefail
cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

uv sync --locked
uv run ty check
uv run ruff check --fix
uv run ruff format
uv run pytest "$@"
