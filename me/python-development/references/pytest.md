# pytest reference

Load this when writing or reviewing tests. Rules live in SKILL.md §8; this is
the detail. ruff `PT` rules enforce most of this mechanically.

## Layout

Mirror the package under a top-level `tests/` directory, one test module per
source module:

```
src/pkg/config.py        → tests/test_config.py
src/pkg/net/client.py    → tests/net/test_client.py
tests/conftest.py        → shared fixtures only; nothing test-specific
```

`pyproject.toml`:

```toml
[tool.pytest.ini_options]
testpaths = ["tests"]
addopts = "-ra --strict-markers"   # report all except passed; unknown markers fail
```

## Typing

Tests are production code for typing purposes (SKILL.md §1 applies):

```python
def test_rejects_negative_port() -> None:
    with pytest.raises(ValueError, match="port must be 0-65535"):
        Config.from_raw({"host": "h", "port": -1})
```

- Every test: `-> None` unless it is a fixture or helper that returns a value.
- Every fixture: return type is the concrete domain type it builds.
- Every parametrized test: parameters annotated with their per-case type.
- `Any` is forbidden here too. A test that needs `Any` to compile is testing
  something whose type is wrong.

## Fixtures

A fixture constructs a real domain value. Never a dict, never a bare mock.

```python
# Good: concrete, reusable, typed
@pytest.fixture
def sample_config() -> Config:
    return Config.from_raw({"host": "localhost", "port": 8080})

# Good: factory fixture when each test needs a variant
@pytest.fixture
def make_user() -> Callable[[str], User]:
    def _make(name: str) -> User:
        return User(name=name, id=next_id())
    return _make

# Bad: untyped dict that every test must know the shape of
@pytest.fixture
def config():
    return {"host": "localhost", "port": 8080}
```

- `return` for setup-only fixtures; `yield` only when there is teardown
  (`PT022` flags `yield` with no cleanup).
- `@pytest.fixture` without parentheses (`PT001`); `scope=` only when
  function scope is genuinely too narrow.
- Mocks only at true boundaries — network, clock, filesystem, subprocess — and
  typed as the `Protocol` they stand in for. Everything else: the real object.

## Assertions

One fact per `assert`. A compound assert hides every fact after the first
failure, so the red run reports one bug at a time.

```python
# Bad
assert result.status == 200 and result.body != "" and result.cached is False

# Good — pytest introspection shows actual vs expected for each
assert result.status == 200
assert result.body != ""
assert result.cached is False
```

Split compound conditions too (`PT018`); never `and` two comparisons.

Use a custom message only when the expected value is not self-evident from
the expression:

```python
assert retry_count == 3, f"expected 3 retries with backoff, got {retry_count}"
```

## Exceptions

```python
# Good: constrained to the real message, one statement inside, check after
with pytest.raises(ValueError, match="port must be 0-65535"):
    Config.from_raw({"host": "h", "port": -1})

# Bad: too broad (PT011) — any ValueError passes
with pytest.raises(ValueError):
    Config.from_raw({"host": "h", "port": -1})

# Bad: multiple statements (PT012) — setup() raising passes the test
with pytest.raises(ValueError):
    setup()
    Config.from_raw({"host": "h", "port": -1})
```

- `match=` takes a regex fragment of the real message; pytest 8.4+ also
  accepts `check=lambda e: ...` for non-message assertions.
- Capture the exception when you need to assert on its attributes:
  `with pytest.raises(HttpError, match="404") as exc_info: ...` then
  `assert exc_info.value.status == 404` outside the block.
- Never assert inside an `except` block (`PT017`); use `pytest.raises`.

## Parametrize

Inputs and expected values together; `ids` that read as case names so the
failure line is self-describing:

```python
@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("8080", 8080),
        ("0", 0),
        ("65535", 65535),
    ],
    ids=["normal", "zero", "max"],
)
def test_parses_port(raw: str, expected: int) -> None:
    assert parse_port(raw) == expected
```

- Tuple names, list of tuples (`PT006`/`PT007` defaults).
- Keep happy-path and exception cases in separate parametrize tables (a
  dedicated `test_rejects_*` with `(raw, match)` pairs) instead of branching
  on a nullable `expected_error` column inside one test.

## Regression tests

For a bug fix: the test is named for the behavior that was broken, asserts
the fixed behavior, and is verified to fail before the fix and pass after
(SKILL.md §9, Loud rung). Keep it focused on that bug — no fixture churn.

## What makes a failure message good

The red output alone must answer *what was expected, what happened, which
case*. That means: one fact per assert, descriptive test and parametrize ids,
concrete fixtures (so the repr in the failure is a real domain object, not a
dict), and `match=` on every `raises`.
