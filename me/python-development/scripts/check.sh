#!/usr/bin/env bash
# Mechanical verification gate for Python projects: lint/format, types, tests.
# Copy into a repo (e.g. as scripts/check.sh or wired to `make check`) and run
# it as the single command that proves a change is done.
# Everything runs through `uv run` so the locked project environment is used.
# Usage: check.sh [--check] [extra pytest args...]
set -euo pipefail
cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

check_only=false
if [[ "${1:-}" == "--check" ]]; then
  check_only=true
  shift
fi

uv sync --locked
if [[ "$check_only" == true ]]; then
  uv run ruff check
  uv run ruff format --check
else
  uv run ruff check --fix
  uv run ruff format
fi
uv run ty check
uv run pytest "$@"
