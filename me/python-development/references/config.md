# Tool configuration reference

Load this when bootstrapping `pyproject.toml` in a new repo, tightening an
existing one, or adopting ty in a codebase that is not yet fully typed.
Rules live in SKILL.md §5–§6; this is the config that enforces them.

## ty

```toml
[tool.ty.rules]
all = "error"   # every rule on; relax one only with a comment saying why
```

- `all = "error"` is the strict setting. Individual rules can be downgraded in
  `[tool.ty.rules]`, but the default is: everything is an error.
- Suppression is `# ty: ignore[rule-name]` with the rule named. ty warns on
  unused suppressions (`unused-ignore-comment`), so stale ignores surface.
- Optional: `respect-type-ignore-comments = false` under `[tool.ty.analysis]`
  so mypy-style `# type: ignore` comments cannot silence ty by accident.

## Adopting ty in an existing codebase

Record history once so new work is held to the standard without a big-bang
rewrite. The baseline is a ratchet: it may only shrink.

```bash
uv run ty check --update-baseline --baseline ty-baseline.json   # once
```

```toml
[tool.ty]
baseline = "ty-baseline.json"
```

```gitattributes
/ty-baseline.json linguist-generated=true   # GitHub collapses it in diffs
```

Commit the baseline. New diagnostics still fail. Fix baseline entries in code
you touch anyway and re-run `--update-baseline` to drop them.

## ruff

```toml
[tool.ruff]
line-length = 100
target-version = "py312"

[tool.ruff.lint]
select = [
  "E", "F",   # pycodestyle + pyflakes
  "I",        # import sorting
  "UP",       # pyupgrade — keeps typing modern (`X | None`, builtin generics)
  "ANN",      # require annotations — lint-level backstop for "annotate everything"
  "B", "SIM", # bugbear + simplification
  "PT",       # pytest style — enforces the test conventions mechanically
  "RUF",
]

[tool.ruff.lint.flake8-pytest-style]
raises-require-match-for = ["*"]   # every pytest.raises needs match= or check=
```

Not selected, deliberately: `D` (docstring style — taste, not correctness),
`COM` (formatter handles trailing commas), `TRY` (opinionated about exception
design; conflicts with the validating-factory pattern), `TC` (moves imports
under `if TYPE_CHECKING:`, which breaks runtime-evaluated annotations such as
Pydantic models unless configured per project).

## pytest

```toml
[tool.pytest.ini_options]
testpaths = ["tests"]
addopts = "-ra --strict-markers"
```

`--strict-markers` makes a typo in a mark name an error instead of a silent
no-op.

## Putting it together

```toml
[project]
name = "pkg"
requires-python = ">=3.12"
dependencies = []

[dependency-groups]
dev = ["pytest>=8", "ruff", "ty"]

[tool.ty.rules]
all = "error"

[tool.ruff]
line-length = 100
target-version = "py312"

[tool.ruff.lint]
select = ["E", "F", "I", "UP", "ANN", "B", "SIM", "PT", "RUF"]

[tool.ruff.lint.flake8-pytest-style]
raises-require-match-for = ["*"]

[tool.pytest.ini_options]
testpaths = ["tests"]
addopts = "-ra --strict-markers"
```

Then copy `scripts/check.sh` into the repo as the gate, and wire it as
`make check` or a pre-commit hook so nobody has to remember it.
