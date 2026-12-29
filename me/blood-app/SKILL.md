---
name: blood-app
description: >
  Production Blood application architecture and engineering standards. Use when
  designing, structuring, building, reviewing, or refactoring a Blood app
  (desktop GUI, daemon, CLI, or multi-package workspace): workspace and package
  layout, service/layer effect boundaries, state and persistence modeling,
  cross-platform FFI and ABI seams, zero-alloc UI and frame budgets, headless
  inspection and deterministic simulation testing, sandboxed Wasm plugins,
  resident hot reload, and mechanical repo guardrails.
---

# Blood Application Architecture

Core rule: **keep domain logic in pure Blood behind swappable services, prove
every boundary mechanically (types, `@budget`, ABI drift tests, headless
simulations), and wire `.Live` once at the process root.**

Language syntax, `std` signatures, ownership modes, and basic CLI commands come
from the `blood` skill; this skill covers architecting, testing, and operating
real Blood applications.

## 1. Workspace and package layout

- **One namespace for the app core, grouped by plain subfolders.** Put
  `src/**/*.blood` under a single `Package` with domain subdirectories and no
  nested `package.blood` files. Definitions move freely across files without
  rewriting callers; mark every free item explicitly `pub` or `priv`.
- **Isolate tests in a `.Leaf` batch.** Editing tests must never invalidate main
  compilation batches.
- **Keep pure libraries `caps: []` with no FFI.** Quarantine OS/GPU FFI inside
  dedicated host packages (`libs/ui`, `libs/app_host`). Only the root app
  package opts in via `Dep { name: "...", allow_ffi: true }`.
- **Pin compiler and sealed `std-store` together.** Pin version + SHA-256 per
  target in a single script, fail if an old top-level `std/` shadows
  `std-store`, and share one `.blood/store` across builds, tests, and compiler
  queries (give hot-reload its own `.blood/hot-store`).

```blood
// src/package.blood
Package {
    name: "myapp"
    entry: "myapp.main"
    caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Random, .Scheduler]
    deps: [
        Dep { name: "ui", allow_ffi: true }
        Dep { name: "myapp_host", allow_ffi: true }
        Dep { name: "protocol" } // pure library: caps: []
    ]
    batches: [
        Batch { name: "myapp", include: ["src/*.blood", "src/**/*.blood"], exclude: ["src/*_tests.blood", "src/**/*_tests.blood"] }
        Batch { name: "tests", marks: [.Leaf], include: ["src/*_tests.blood", "src/**/*_tests.blood"] }
    ]
}
```

## 2. Effect boundaries: services and layers

Every external capability (HTTP, persistence, clipboard, windowing, IPC, system
queries) is a Blood `service` with swappable layers:

```blood
pub service Store {
    fn read_checked(path: str) -> ConfigRead
    fn write_private(path: str, text: str) -> bool
}

pub layer Store.Live: Store needs { std.sys.Fs, app_host.DesktopHost } { ... }
pub layer Store.None: Store { ... }

// Composed once in src/host/app_services.blood
pub layer AppServices = { Http, Store, Panel, ControlSocket, ... }
pub layer AppLive = { Http.Live, Store.Live, Panel.Live, ControlSocket.Live, ... }
pub layer AppDemo = { Http.None, Store.None, Panel.Live, ControlSocket.Live, ... }
```

- **Wire `.Live` / `.Demo` / `.Test` only at process roots.** Provide `AppLive`
  or `AppDemo` once in `src/main.blood` (and any dev host), and `AppTest` in
  test suites — **never** `provide { Foo.Live }` inline inside handlers.
- **Declare narrow `needs` on leaves.** Leaf modules ask only for the service
  they touch (`needs { Http }`); top-level orchestrators declare
  `needs { AppServices }`.
- **Quarantine raw `extern service`s.** Only thin host adapter files
  (`src/host/*_service.blood`) and process roots may name raw FFI services.
- **Keep test-only layers in `*_tests.blood`.** No-op or fault-injecting layers
  (`Panel.None`, `Input.Untrusted`) live under tests so production builds carry
  zero unwired test exports.
- **Use `std.sys.Clock.now()` for monotonic time everywhere in production.**
  Reserve `std.perf.now_ns()` for benchmarks and tests so simulations can drive
  deterministic clocks.

## 3. State modeling, persistence, and privacy

- **Thin root spine + cohesive sub-state structs.** Keep hot navigation/loop
  fields on the root state struct and group everything else into domain
  sub-structs (`rt`, `panel`, `overlay`, `input`, `catalog`, `live`) in a
  companion `main_state.blood`.
- **Centralize mode and privacy gates.** Route environment checks through single
  methods (`st.is_live()`, `st.redacts_private()`) rather than scattering
  `!st.demo && !st.headless` flags.
- **Three-state config reads prevent silent overwrite.** Model disk reads as
  `ConfigRead.Text | Missing | Failed` (distinguishing absent files from I/O,
  UTF-8, or size-limit failures). Refuse to overwrite a `Failed` config file.
- **Atomic `0600` writes for private state.** Bound read sizes explicitly,
  write user secrets/history atomically with `0600` permissions, and never log
  or commit real user data (use `--demo` fixtures for proofs and screenshots).
- **Present before expensive refresh.** Bind control sockets and paint frame 0
  first; defer heavy catalog scans and live refreshes to the post-show tick.

## 4. Cross-platform FFI and ABI seams

- **Split the platform seam in two:**
  1. **Surface & GPU (`ui.WindowHost`):** window lifecycle, input events, frame
     presentation, text measurement, IME, accessibility.
  2. **Desktop OS services (`DesktopHost`):** apps, clipboard, watchers, HTTP,
     IPC, notifications, hardware.
  Report optional platform features via a `Capabilities` bitmask and return a
  clean `0` ("unavailable") fallback on platforms lacking an operation.
- **Blood is the single source of truth for C and GPU structs.** Annotate ABI
  structs with `@repr(C, nopad) @derive(abi.C, abi.Metal, Copy)`, use explicit
  padding and `simd<f32, 4>` / `simd<f16, 4>`, and generate checked-in C/shader
  headers from Blood — never pack bytes manually.
- **Test ABI drift automatically.** Write a Blood test (`abi_tests.blood`) that
  parses the checked-in C header and verifies every `extern service` symbol's
  machine-word arity (each slice `[T]` passes 2 words: pointer + length),
  return presence, and shared `#define` constants.
- **Harden the native side.** Compile all C/ObjC host sources with
  `-Wall -Wextra -Werror`, keep each native file `<= 800` lines, and back
  boundary invariants (SSRF, zip/archive bounds, env scrubbing, image bombs)
  with a native test harness invoked from Blood tests.

## 5. UI architecture and zero-alloc hot paths

- **Enforce `@budget(max_heap_allocs: 0)` on hot paths.** Put it on per-frame
  color lookups, quad/instance encoding, hit-testing, and scroll/layout math so
  the compiler proves warm frames do not allocate.
- **Pre-allocate loop and layout buffers.** Scope event/poll slices inside
  `provide { Arena } { ... }` around the main loop, and reuse layout/encode
  scratch buffers across frames (`.clear()` / `.begin()`, never fresh `Vec`s
  every tick).
- **Draw and hit-test from the same rect.** Every interactive control has one
  `*_rect()` (or laid-out node ID) used for both rendering and pointer
  hit-testing (with a forgiving margin).
- **Centralize design and color tokens.** Keep spacing, radii, and type scale
  in one `design.blood` and `O(1)` semantic color tables in `theme.blood`. Use
  one parameterized shared primitive per visual pattern (header, footer,
  selection surface, empty state) rather than hand-drawing variants.
- **Make invalid UI states unrepresentable.** Use tagged enums carrying only
  legal fields per mode (e.g., `SurfaceMode.Standard` vs `FloatingPanel` vs
  `OverlayHud` vs `Headless`) instead of bags of conflicting booleans.

## 6. Verification: headless inspection and simulation

- **Never use OS screen automation (`screencapture`, `xdotool`, `osascript`).**
  Build headless verification into the binary itself:
  - `--demo --headless-daemon --socket <path>` opens an offscreen surface with
    no window or focus theft.
  - A control CLI (`ctl inspect`, `ctl screenshot`, `ctl mode`, `ctl logs`)
    returns the semantic UI tree, exact control rects, GPU layout audit
    warnings, and offscreen PNGs.
  - A deterministic `--motion-trace` runner audits springs and scroll curves at
    fixed cadence (e.g. 120 Hz).
- **Share typed wire structs across CLI, IPC, and MCP.** Derive `@derive(std.Json)`
  once on control argument structs and reuse them for CLI subcommands, socket
  IPC, and any stdio MCP JSON-RPC server.
- **Write deterministic, shrinkable property simulations.** Model stateful user
  flows as single-character ASCII opcode traces over `AppTest` with a synthetic
  clock. On invariant failure, delta-shrink the trace from a clean fixture and
  print a minimal `REPLAY=<trace>` string independent of RNG changes.

## 7. Extensibility and resident hot reload

Use these patterns when an app needs user extensions or live code reload:

- **Tier extensibility by risk and complexity:**
  1. Declarative manifests (`toml`) with URL templates or direct `argv` arrays
     (never shell interpolation).
  2. Sandboxed WebAssembly plugins via a pure-Blood interpreter (`bwasm`) — no
     JIT, no WebView — with bounded linear memory (zeroed on trap/close),
     separate event/view fuel budgets, pure views (host calls rejected during
     init/view), and host-injected secrets so guests never see raw tokens.
  3. Generate a thin guest entry shim that bridges `std.sys.Clock`,
     `std.sys.Random`, and `std.Log` so plugin authors write plain Blood with
     zero FFI boilerplate.
- **Resident hot reload (`std.hot`):** Separate persistent domain state from
  view scratch state in distinct `std.hot` boxes; pair every `box_take` with
  `defer box_put`. Let the *old* image drop its own scratch box before entering
  the new image, prepare `dlopen` off-thread, commit function pointers on the
  main thread, and fall back to session export/restore when `StateAbiHash`
  changes.

## 8. Mechanical guardrails (ladder of enforcement)

Encode every architectural lesson at the highest rung the machine can check:

| Rung | Mechanism in Blood apps | Examples |
| --- | --- | --- |
| 1. Impossible | Types, `caps`, `@budget`, `abi` | `caps: []` pure pkgs, tagged state enums, `@budget(max_heap_allocs: 0)`, `@repr(C, nopad) @derive(abi.C)` |
| 2. Automatic | Build scripts & codegen | Generated C/shader headers, `blood-lint.json` `{"lexicon": true}`, `write-build-info.sh` |
| 3. Loud | Automated tests | `abi_tests.blood` header drift check, shrinkable simulation suites, `--motion-trace`, native security tests |
| 4. Flagged | `scripts/style-lint.sh` + `blood lint` | Hard `<= 800` line cap (Blood + C/ObjC), no inline `.Live`, no raw FFI outside adapters, no `std.perf.now_ns()` in prod, char literals (`'a'`) over magic ASCII ints, named SWAR hex masks, zero Python (repo tools in `tools/*.blood`) |
| 5. Prose | Docs / `AGENTS.md` | Last resort only; never for a rule that already failed twice |

Prefer Blood's compiler store over text search: `blood show --callers`,
`blood test --list`, `blood lint`, and `blood lint --dead --entry <root>`.
Log confusing compiler refusals or slow runs before working around them.

## 9. Anti-patterns

- Providing `.Live` layers inline inside feature handlers instead of the root.
- Naming `DesktopHost` / `WindowHost` directly in domain or view modules.
- Overwriting config files after a read failure instead of separating `Missing`
  from `Failed`.
- Hand-packing FFI/GPU byte structs or skipping header-vs-Blood ABI drift tests.
- Allocating inside per-frame encode/hit-test paths without `@budget(max_heap_allocs: 0)`.
- Computing separate hit-test geometry from draw geometry.
- Automating live OS windows/screens in tests instead of headless offscreen
  inspection and deterministic simulation.
- Letting files grow past 800 lines or adding Python helper scripts alongside
  Blood (`tools/*.blood` keeps one toolchain).

## 10. Self-check before done

- [ ] Pure packages declare `caps: []`; raw FFI lives only in host adapters and roots.
- [ ] `.Live` / `.Demo` / `.Test` layers are provided only at process/test roots.
- [ ] Production code uses `std.sys.Clock.now()` and single `is_live()` / privacy gates.
- [ ] Cross-language ABI structs use `@repr(C, nopad) @derive(abi.C, ...)` and pass drift tests.
- [ ] Per-frame hot paths carry `@budget(max_heap_allocs: 0)` and reuse scratch buffers.
- [ ] Tests, `blood lint`, `blood lint --dead --entry <root>`, and `style-lint.sh` pass with zero warnings (including Clang/shader warnings).
- [ ] UI changes are verified headless (`--demo` + inspect/screenshot/motion-trace), never via OS screen capture or real user data.
