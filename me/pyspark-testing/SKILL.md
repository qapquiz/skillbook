---
name: pyspark-testing
description: >
  Spark test suite structure and speed. Use when writing, reviewing, or
  debugging pytest tests for pyspark/deltaspark, structuring test tiers
  (unit / spark / integration / parity), building SparkSession conftest
  fixtures, tuning Spark for tests, diagnosing slow Spark tests, or
  setting up Delta Lake, pytest-xdist, or Spark Connect for test runs.
disable-model-invocation: true
---

# PySpark Testing

Core rule: **never start a JVM you don't need, never start one twice, and
keep per-test work off the JVM.** Fast Spark suites are built on JVM
economics, not on making Spark faster.

Generic pytest conventions (typing, one fact per assert, fixture style) come
from the `python-development` skill; this skill covers only Spark-specifics.

## 1. Iron rules

1. **JVM startup is paid once per process, not per test.** One
   session-scoped SparkSession; N xdist workers = N JVMs — budget cores
   accordingly (`local[cpu // workers]`).
2. **Small data with explicit schemas.** Hundreds of rows,
   `createDataFrame(rows, "col type, ...")` — never `inferSchema` in tests.
3. **Static Spark configs go in the builder, nowhere else.**
   `spark.sql.extensions` and catalog plugins only work before
   `getOrCreate()`; `spark.conf.set` cannot set them later.
4. **Fail-closed on unsupported APIs.** A shim raising
   `NotImplementedError` is safe; one that returns approximately-right
   answers poisons the suite.
5. **Delta semantics are only tested on real Spark.** MERGE, time travel,
   schema evolution, concurrency — never on mocks or shims.
6. **Pin `PYSPARK_PYTHON`/`PYSPARK_DRIVER_PYTHON` to `sys.executable`.**
   Version-mismatched workers fail every task and retry.

## 2. Tier structure

```text
tests/
├── unit/         # no pyspark import; milliseconds
├── spark/        # local SparkSession; sub-second after warmup
├── integration/  # real S3/metastore/cluster; CI only
└── parity/       # same scenarios on shim + real engine
```

```ini
[pytest]
markers =
    unit: no JVM
    spark: needs SparkSession
    integration: external systems
addopts = -m "not integration" --durations=10
```

Loop = `pytest` (fast tiers only). CI / pre-push = `pytest -m ""`
(everything).

## 3. Canonical conftest (local-JVM tier)

```python
"""Shared pytest fixtures for Spark tests.

Test modules call SparkSession.builder.getOrCreate() themselves; the session
created here is the one they get back, so these settings apply to the whole run.
"""

from __future__ import annotations

import os
import sys
from collections.abc import Iterator
from contextlib import contextmanager
from typing import Final

import pytest

from pyspark.sql import SparkSession

# Spark Python workers default to `python3` from PATH, which can be a different
# interpreter than the one running pytest. PySpark rejects mismatched minor
# versions, so every task fails and retries. Pin workers to pytest's interpreter.
os.environ.setdefault("PYSPARK_PYTHON", sys.executable)
os.environ.setdefault("PYSPARK_DRIVER_PYTHON", sys.executable)

TEST_SPARK_CONF: Final[dict[str, str]] = {
    # Test data is tiny; the default 200 shuffle partitions only add per-job
    # overhead. For a test that shuffles real volumes, use shuffle_partitions().
    "spark.sql.shuffle.partitions": "1",
    "spark.default.parallelism": "2",
    "spark.ui.enabled": "false",
    "spark.ui.showConsoleProgress": "false",
    "spark.sql.session.timeZone": "UTC",
    # Unique per process: concurrent pytest runs never share a warehouse.
    "spark.sql.warehouse.dir": f"/tmp/pytest-spark-warehouse-{os.getpid()}",
    # Delta — static, builder-only (spark.conf.set cannot set these later):
    "spark.sql.extensions": "io.delta.sql.DeltaSparkSessionExtension",
    "spark.sql.catalog.spark_catalog": "io.delta.sql.DeltaCatalog",
    "spark.databricks.delta.snapshotPartitions": "2",
}


def spark_local_threads() -> int:
    """Split cores across xdist workers so local[N] doesn't oversubscribe."""
    workers = int(os.environ.get("PYTEST_XDIST_WORKER_COUNT") or 1)
    return max(1, (os.cpu_count() or 1) // workers)


def get_test_spark() -> SparkSession:
    """Return the process-wide test session, creating and warming it once."""
    builder = SparkSession.builder.appName("pytest-pyspark-local-testing")
    builder = builder.master(f"local[{spark_local_threads()}]")
    for key, value in TEST_SPARK_CONF.items():
        builder = builder.config(key, value)
    spark = builder.getOrCreate()
    spark.sparkContext.setLogLevel("ERROR")
    return spark


@contextmanager
def shuffle_partitions(spark: SparkSession, n: int) -> Iterator[None]:
    """Temporarily raise shuffle parallelism for a test moving real data."""
    key = "spark.sql.shuffle.partitions"
    old = spark.conf.get(key)
    spark.conf.set(key, str(n))
    try:
        yield
    finally:
        spark.conf.set(key, old)


def pytest_configure(config: pytest.Config) -> None:
    config.addinivalue_line("markers", "spark: needs a SparkSession")


def pytest_collection_modifyitems(config: pytest.Config, items: list[pytest.Item]) -> None:
    """Warm the JVM only when this run actually contains spark-marked tests."""
    if any(item.get_closest_marker("spark") for item in items):
        get_test_spark()


@pytest.fixture(scope="session")
def spark() -> Iterator[SparkSession]:
    """Session-scoped SparkSession; yields the warmed shared session."""
    yield get_test_spark()
```

**Never warm up in `pytest_sessionstart` unconditionally** — it taxes
unit-only runs with JVM boot.

The warmup hook is load-bearing, not just an optimization: test modules
create their session via `builder.getOrCreate()`, and config correctness
depends on `get_test_spark()` running first. Unmarked spark tests →
default-config session (200 shuffle partitions, no Delta extension → Delta
writes fail).

If a test ever OOMs the driver: in local mode `builder.config("spark.driver.memory")`
is read **after** the JVM launches and silently does nothing. The fix goes in
the environment before the first spark import:
`os.environ.setdefault("PYSPARK_SUBMIT_ARGS", "--driver-memory 2g pyspark-shell")`.

## 4. Legacy suite without tier separation yet

Mark, don't move. Level 0 — most tests need Spark: mark only the pure ones
`unit` and warm unless the run is unit-only:

```python
def pytest_collection_modifyitems(config: pytest.Config, items: list[pytest.Item]) -> None:
    if all(item.get_closest_marker("unit") for item in items):
        return
    get_test_spark()
```

Level 1 — add `pytestmark = pytest.mark.spark` per spark test file; the
section-3 hook then works as designed. Level 2 — `git mv` into
`tests/unit/` / `tests/spark/` only when the directories describe reality.

## 5. Delta discipline

- Per-test tables write to `tmp_path` (unique per test → no `_delta_log`
  collisions, no xdist write conflicts, free cleanup).
- Read-mostly fixtures (long history, partitioned tables): build once per
  session in a shared dir, treat as immutable.
- Fixture building may use `deltalake` (delta-rs, no JVM) — plain
  appends/merges only; exotic writer features (deletion vectors,
  clustering, CHECK constraints) → build with Spark. Verify roundtrip once.
- Streaming tests: `trigger(availableNow=True)` + memory sink, never
  sleep-based.
- Delta session config is centralized in conftest (`TEST_SPARK_CONF`); a
  module that adds it to its own builder silently forks session setup.

## 6. Warm-JVM option (Spark Connect)

Start a Spark Connect server once and connect from every pytest run — the
JVM amortizes across runs instead of booting per run.

- `sbin/start-connect-server.sh` + `SparkSession.builder.remote("sc://localhost")`
  in the session fixture.
- Delta over Connect requires Delta 4.x / Spark 4.x (preview).
- No RDD API over Connect (`spark.sparkContext` unavailable).
- Client and server pyspark versions must match exactly.

## 7. Slow-test playbook

One test much slower than the rest? Bucket first with `pytest --durations=25`:

| Symptom                               | Cause                                                        | Fix                                              |
| ------------------------------------- | ------------------------------------------------------------ | ------------------------------------------------ |
| Time ≈ round number (60/100/120 s)    | retry/timeout loop, metastore backoff, sleep                 | find the wait, not the compute                   |
| Slow first Delta op only              | lazy jar resolution (ivy/maven download)                     | pre-warm in session fixture                      |
| Slow shuffle/aggregation              | `shuffle.partitions=1` + real data volume → single-threaded spill | `shuffle_partitions(spark, 8)`; shrink data |
| Slow join                             | broadcast build on big side (broadcast timeout ~300 s)       | `autoBroadcastJoinThreshold=-1` or shrink side   |
| Slow scan                             | many tiny files / huge snapshot / network store              | compact fixture; local FS                        |
| Slow per-row loop                     | Python UDF over many rows                                    | native functions or shrink rows                  |
| Time invisible in py-spy              | blocked on JVM socket read (py-spy sees native wait)         | enable `spark.eventLog.enabled`, read stage timings |

Line count of the test is irrelevant — data volume, IO, and waits are the
cost drivers.

## 8. Version pinning

- delta-spark 3.2.x ↔ Spark 3.5.x; delta-spark 4.x ↔ Spark 4.x. Mismatch
  fails at session creation.
- `delta-connect-server` + `protobuf-java` server-side must match
  `delta-spark` client-side exactly.

## 9. Anti-patterns

- Mocking SparkSession / shim-testing Delta logic → false confidence.
- `pytest_sessionstart` eager warmup for all runs.
- Module-level `from pyspark.sql import functions as F` in code you want
  to run on a shim — inject `spark`/`F` as parameters instead.
- Shared mutable Delta tables between tests; relative warehouse paths.
- `collect()` on wide frames; schema inference; coverage in the dev loop.
- `local[*]` under xdist (workers × cores oversubscription).

## 10. Self-check before done

- [ ] `pytest` runs the fast tiers with zero JVM unless spark tests selected
- [ ] `--durations` shows no spark-tier test over 5 s
- [ ] Static Delta/extension configs present in builder, not `conf.set`
- [ ] Delta writes isolated to `tmp_path`; shared fixtures immutable
- [ ] Parity suite green on real engine pre-push
