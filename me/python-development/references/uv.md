# uv reference

Load this when creating a project, adding/removing dependencies, setting up CI,
or writing a standalone script. Rules live in SKILL.md §7; this is the detail.

## Project lifecycle

```bash
uv init                      # new project (creates pyproject.toml)
uv python pin 3.12           # fix the interpreter version in .python-version
uv add httpx                 # runtime dependency
uv add "httpx>=0.20"         # with an explicit constraint
uv add --dev pytest ruff ty  # dev group (PEP 735 [dependency-groups]) — never shipped
uv add --group lint ruff     # a named group beyond dev
uv remove httpx              # remove from pyproject + lock + .venv together
uv sync                      # recreate .venv exactly from uv.lock
uv sync --locked             # fail if lock and pyproject disagree (CI)
uv lock                      # re-resolve the lockfile without installing
uv run <cmd>                 # run anything inside the project environment
uv run python script.py      # scripts run through uv too
uvx <tool>                   # one-off tool outside any project (e.g. uvx ty)
uv tree                      # inspect the resolved dependency tree
```

## What uv owns

| File          | Role                                                | Commit? |
| ------------- | --------------------------------------------------- | ------- |
| `pyproject.toml` | declared dependencies and constraints             | yes     |
| `uv.lock`     | the single resolved version set — source of truth   | yes     |
| `.venv/`      | disposable; rebuilt by `uv sync` from the lock      | never   |
| `.python-version` | written by `uv python pin`                      | yes     |

`uv add` updates all three (pyproject, lock, venv) atomically. Hand-editing a
dependency list desyncs them — that's why the rule is "only `uv add`/`uv remove`".

## Dev groups

```toml
[dependency-groups]
dev = [
  "pytest>=8",
  {include-group = "lint"},   # groups can nest
]
lint = ["ruff", "ty"]

[tool.uv]
default-groups = ["dev"]      # synced by default; "all" enables every group
```

- `--dev` is an alias for `--group dev`.
- Runtime deps go in `[project] dependencies`; dev deps never do — they are
  excluded from published metadata.
- Groups must be mutually compatible; uv resolves all of them into one lock.
- Shared pins that apply to every resolver: `[tool.uv] constraint-dependencies`.

## Standalone scripts (PEP 723)

A script that is not part of the project carries its own deps; `uv run` reads
them and builds an ephemeral env — no shared venv, no install step:

```python
# /// script
# requires-python = ">=3.12"
# dependencies = ["httpx>=0.27"]
# ///
import httpx
```

```bash
uv run script.py             # resolves + runs
uv add --script script.py rich   # add a dep to a script's header
```

## CI

```yaml
- uses: astral-sh/setup-uv@v5
- run: uv sync --locked      # exact env from the committed lock
- run: uv run ty check && uv run ruff check && uv run ruff format --check && uv run pytest
```

`uv sync --locked` is the gate that makes a stale lock fail before tests do.

## Migrating an existing project

```bash
uv init                      # adds [project] if missing; keep existing metadata
uv add --dev pytest ruff ty
uv add <each runtime dep>    # or: uv add -r requirements.txt
uv python pin <version>      # then delete requirements.txt and any setup.py
```

Commit `uv.lock`; delete `.venv` if one was created by another tool.
