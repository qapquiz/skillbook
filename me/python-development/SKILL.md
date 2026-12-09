---
name: python-development
description: >
  Python development standards. Mandatory: fully statically typed code with
  concrete types — Any is forbidden. Use when writing, editing, reviewing,
  refactoring, or debugging Python code, adding functions/classes/modules,
  parsing external data, writing tests (pytest), managing dependencies or
  environments (uv), enforcing invariants by type, or configuring type
  checking (ty) and lint/format (ruff).
---

# Python Development

Non-negotiable core rule: **every value has a concrete, statically known type.
`Any` does not exist in this codebase.** A type checker must be able to prove
what every expression is. If the checker can't, the code is wrong even if it runs.

## 1. Annotate everything

- Every function: full parameter types AND return type. No exceptions, including
  `__init__` (return `None` explicitly), tests, and one-liners.
- Every module-level variable that isn't inferable from its initializer.
- Every class attribute.
- Never rely on implicit `Any` from unannotated parameters, missing return
  types, or untyped third-party libraries.

```python
# Bad
def scale(x, factor):
    return x * factor

# Good
def scale(x: float, factor: float) -> float:
    return x * factor
```

## 2. Use the narrowest concrete type

Pick the smallest type that describes the value. Wider types hide bugs.

| Instead of                 | Use                                                        |
| -------------------------- | ---------------------------------------------------------- |
| `Any`                      | the actual type                                             |
| `str` for a fixed set      | `Literal["get", "post"]` or an `enum.StrEnum`               |
| `int` for an ID            | `NewType("UserId", int)`                                    |
| `list` (bare)              | `list[Item]`                                                |
| `dict[str, Any]`           | a `dataclass`, `TypedDict`, `NamedTuple`, or Pydantic model |
| raw recursive JSON         | `type JsonValue = None \| bool \| int \| float \| str \| list[JsonValue] \| dict[str, JsonValue]` |
| `tuple` (bare)             | `tuple[int, str]` (fixed) or `tuple[float, ...]` (variable) |
| `Optional[X]`              | `X \| None` (PEP 604)                                       |
| `object`-or-`Any` callback | `Callable[[Request], Response]`                             |
| `Callable[..., Any]` wrap  | `ParamSpec` (`def wrap[**P, R](fn: Callable[P, R]) -> Callable[P, R]`) |
| `**kwargs: Any`            | `**kwargs: Unpack[OptsTypedDict]` (PEP 692)                 |
| duck-typed parameter       | a `Protocol` describing exactly what you call               |

Structuring rules:

- **No stringly-typed values.** If a string can only be one of a few values,
  it is a `Literal` or an `Enum`.
- **No dict-shaped data crossing function boundaries.** Parse it once at the
  boundary into a named type; pass the named type everywhere else.
- Input parameters may use abstract types (`Sequence[T]`, `Iterable[T]`,
  `Mapping[K, V]`, `Iterator[T]`); return types use concrete containers
  (`list[T]`, `dict[K, V]`) so callers know what they got.
- Make classes generic when they wrap a value type: `class Result[T]` (3.12+)
  or `class Result(Generic[T])`.

```python
# Bad: shape is unknown, checker is blind, typos pass silently
def create_user(payload: dict[str, Any]) -> Any:
    return db.insert(payload["name"], payload["emial"])  # typo, no error

# Good: validated once at the boundary, concrete everywhere after
class NewUser(TypedDict):
    name: str
    email: str

def parse_new_user(raw: Mapping[str, object]) -> NewUser:
    # check keys/types here, raise on bad input
    ...

def create_user(user: NewUser) -> UserId:
    return db.insert(user["name"], user["email"])  # typo is a type error
```

## 3. Handle the genuinely-unknown correctly

When a value's type truly can't be named, `object` is the escape hatch: it
forbids operations until you narrow.

1. Type it `object`.
2. Narrow immediately (`isinstance`, `TypeIs` — preferred over `TypeGuard` because it narrows the `else` branch too — or `cast` with a comment).
3. Do not let `object` leak past the function where it is narrowed.

```python
# Bad
def parse(data: Any) -> int:
    return data.value  # checker: silent

# Good
def parse(data: object) -> int:
    if isinstance(data, Payload):
        return data.value
    raise TypeError(f"expected Payload, got {type(data).__name__}")
```

## 4. Untyped third-party code

- Prefer libraries that ship types or have typeshed stubs; install stub packages
  (`types-requests`, `types-PyYAML`, ...).
- If a library has no stubs, add a minimal `.pyi` for just the functions you
  use, with concrete types. Do NOT blanket-suppress unresolved imports (e.g.
  a wide glob in `[tool.ty.analysis] allowed-unresolved-imports`) or wrap
  imports in `Any`.
- Adapters that call untyped libraries concentrate `cast`/narrowing in one
  small module; typed wrappers are what the rest of the code imports.

## 5. Escape hatches (rare, justified, reviewable)

Allowed only with a same-line justification, and only for `object`, `cast`, or
a targeted ignore code:

- `cast(T, x)` — allowed when you can prove more than the checker can.
  Must come with a comment stating the proof or the runtime check that backs it.
- `# ty: ignore[rule-name]` — must name the rule and say why. Bare
  `# ty: ignore` is forbidden (it silences future errors too). ty also flags
  unused suppressions, so stale ignores surface automatically.
- `Any` — forbidden everywhere, including tests, fixtures, and scripts.

## 6. Always check with ty, ruff, and pytest

Every change is verified by machine before it counts as done. Run from the
project root so all three pick up `pyproject.toml` config:

```bash
uv run ruff check --fix # lint (auto-fix, then resolve what's left)
uv run ruff format      # format
uv run ty check         # type check post-fix code — zero errors, zero warnings
uv run pytest           # all green; new behavior has a test
```

Run everything through `uv run` so the project's locked environment is used,
never whatever happens to be on `PATH`. `check.sh` already does this (pass
`--check` in CI for a non-mutating run).

If the repo has no gate script yet, copy `scripts/check.sh` from this skill's
directory into the repo (e.g. wired as `make check`) so verification is one
command nobody has to remember.

**Existing projects:** if the codebase isn't fully typed yet, hold new work to
the standard without fixing history first — record a ty baseline once and
never grow it (see `references/config.md`). If an existing repo is already
standardized on another toolchain (e.g. `mypy`/`pyright` or `poetry`), follow
the repo's toolchain unless asked to migrate.

- `ty` is the default type checker. Do not add mypy/pyright to new or
  ty-based repos. Suppression comments use ty rule names
  (`# ty: ignore[unsupported-operator]`).
- `ruff` is the default linter/formatter. Do not add flake8, black, isort,
  pylint, or autoflake — ruff replaces all of them.
- `pytest` is the test runner. Plain test functions, no unittest boilerplate.
- A task is not finished while any check fails. Never silence a diagnostic
  without a named rule and reason (see §5).
- If `ty` isn't installed, run it on the fly: `uvx ty check`.

Config lives in `pyproject.toml`: `[tool.ty.rules] all = "error"` and a
ruff `select` that includes `ANN` (annotations) and `PT` (pytest style), so
§1 and §8 are lint-enforced. Read `references/config.md` when bootstrapping
or tightening a repo.

## 7. Always use uv

uv is the default environment and dependency manager. Do not introduce pip,
venv, virtualenv, poetry, pipenv, or conda (in an existing repo already
standardized on another tool, follow the repo unless asked to migrate). uv
reads `pyproject.toml`, resolves once into `uv.lock`, and owns `.venv` —
nothing is ever installed by hand.

```bash
uv add httpx                 # runtime dependency
uv add --dev pytest ruff ty  # dev group — never shipped
uv sync --locked             # recreate .venv exactly from uv.lock
uv run <cmd>                 # run anything inside the project environment
uvx <tool>                   # one-off tool outside any project
```

- Every command runs via `uv run`; a bare `python`/`pytest` on `PATH` is the
  wrong interpreter and a silent bug. Standalone scripts carry a PEP 723
  `# /// script` header with their own deps.
- Dependencies change only through `uv add`/`uv remove`, which update
  `pyproject.toml` + `uv.lock` + `.venv` together. Never hand-edit a
  dependency list or `uv pip install` into the project env.
- Commit `uv.lock`; `uv sync --locked` in CI fails if lock and `pyproject`
  disagree. Test-only packages go in the `dev` group.

Read `references/uv.md` when creating a project, migrating one, setting up
CI, or writing a standalone script.

## 8. Pytest conventions

Tests are the Loud rung of the ladder: the failure message alone must tell a
future reader what was expected and what happened. Write every test so that
a red run is diagnosable without reading the test body.

- **Layout** mirrors the package: `src/pkg/config.py` →
  `tests/test_config.py`, `src/pkg/net/client.py` →
  `tests/net/test_client.py`. Shared fixtures in `tests/conftest.py` only.
- **Plain functions and `assert`** — no `unittest` classes, no
  `self.assertEqual`, no `pytest.fail()` in place of an assert.
- **Fully typed like production code** (§1): every test, fixture, and helper
  annotated; `Any` is forbidden here too.
- **Fixtures build concrete domain values** — a fixture's return type is the
  type it constructs (`-> Config`), never a dict or a mock. Mock only at true
  boundaries (network, clock, filesystem), typed as the `Protocol` it
  stands in for.
- **One fact per assert.** Never `and` two comparisons: the first failure
  hides the rest.
- **`pytest.raises` always takes `match=`** with a fragment of the real
  message and wraps exactly one statement; setup and post-checks live
  outside the block.
- **Parametrize** inputs and expected values together, with `ids` that read
  as case names.
- **Regression tests** are named for the broken behavior, assert the fixed
  behavior, and fail before the fix (§9).

ruff `PT` enforces the mechanical parts (§6). Read `references/pytest.md`
when writing fixtures, parametrize tables, exception tests, or configuring
pytest.

## 9. Enforce by type first, then climb the ladder

When you hit a bug, a repeated mistake, or a fragile invariant, don't just fix
it locally — encode it so the machine enforces it from now on. Start at the
top of this ladder and stop at the highest rung you can finish and verify
now. One rung per lesson; type + test + comment for the same lesson is
over-engineering.

1. **Impossible — make the mistake not type-check.** strict ty is our
   compiler: reshape types until the wrong code cannot be written.
   - Wrong kind of value passed → `str`/`int` becomes a `NewType`,
     `Literal`, or `Enum`.
   - Invalid value possible → parse once in a validating factory
     (`Config.from_raw`); the raw constructor is private.
   - Invalid combination of fields → union of dataclasses over optional
     flags (`Connected | Disconnected`, not `host: str | None`).
   - Expected, recoverable failure → `Ok[T] | Err[E]` or a domain union
     (`Found | NotFound`) rather than an invisible exception.
   - Missed case → exhaustive `match` ending in `assert_never()`.
   - Raw external data → validated once at the boundary (§2), so unchecked
     values cannot exist downstream.
2. **Automatic.** The right thing happens without anyone remembering:
   formatter, codegen, scaffold, a `make` target that runs the whole step,
   a default already set to the safe value.
3. **Loud — test it.** What types cannot express (behavior, ranges,
   ordering, integration) becomes a pytest test that fails with a message
   naming the fix. Bug fixes ship with a regression test that failed before
   the fix.
4. **Flagged.** ruff/ty rule or pre-commit hook for patterns the type system
   sees only weakly.
5. **Default / prose** — last resort, never for a lesson that already bit
   twice.

Verify each rung by violating it: write the wrong code on purpose. Types →
`ty check` must reject it; tests → `pytest` must fail with a clear message.
If it doesn't fail, it's decoration — delete it or climb higher.

The point is mechanical verification: after a change, correctness is proven
by `ty check && ruff check && pytest`, not by re-reading the diff. If you
find yourself re-checking the same property by inspection twice, climb a
rung — make a type or a test hold it, so nobody (human or LLM) has to
remember it again.

## 10. Self-check before done

- [ ] No `Any` in the diff (ruff `ANN401` catches annotations; inspect the
      diff for `typing.Any` imports or variable annotations).
- [ ] No bare `# ty: ignore`; every ignore names its rule and reason.
- [ ] No `dict[str, Any]` / bare `dict` / bare `list` crossing a function boundary.
- [ ] `ty check` passes with zero diagnostics on changed files.
- [ ] `ruff check` and `ruff format --check` report nothing.
- [ ] New/changed behavior has a pytest test; fixed bugs have a regression
      test that failed before the fix.
- [ ] All commands ran through `uv run`; no bare `pip`/`python`/`pytest`.
- [ ] Dependencies changed via `uv add`/`uv remove`; `uv.lock` committed and
      `uv sync --locked` clean.
- [ ] Every new test is fully typed, asserts one fact per line, and uses
      `pytest.raises(..., match=...)` with a single statement in the block.
- [ ] Lessons from this task were encoded at the highest reachable rung (§9),
      not left as prose.
