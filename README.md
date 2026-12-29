# skillbook

A multi-subset repository of Agent Skills compatible with [`npx skills`](https://github.com/vercel-labs/skills).

## Subsets

### `dodo`

Source: [@DODOREACH on X](https://x.com/DODOREACH/status/2119808568870502804).

| Skill | Description |
| :--- | :--- |
| `dodo-talk` | Respond using ASD-STE100 Simplified Technical English and BLUF, with SBAR for handovers and status updates (`disable-model-invocation: true`) |

### `kitlangton`

Source: [Skills — Kit Langton](https://skills.kitlangton.com/) (`https://skills.kitlangton.com/llms.txt`).

| Skill | Description |
| :--- | :--- |
| `api-design` | Design or audit an API, module boundary, or codebase structure using six lenses |
| `catch-up` | Scannable plain-Markdown status summary grouped by theme |
| `decisions` | Walk through open decisions strictly one per message in plain Markdown |
| `first-principles` | Break through apparent tool, API, or library limits from first principles |
| `pr-brief` | Single-screen PR/branch review brief (verdict, size bar, Mermaid map, confidence, risk) |
| `simplify` | Simplify code by deleting unnecessary concepts, state, indirection, and work |
| `swarm` | Multi-stage Code Mode `agent()`/`llm()` swarm workflow |

### `me`

Source: original, written with `encode-lessons` (ladder of enforcement) as the guiding method.

| Skill | Description |
| :--- | :--- |
| `blood-app` | Production Blood application architecture and standards: single-namespace workspace + `.Leaf` test batches, swappable service/layer effect boundaries, cross-platform FFI & `@derive(abi.C)` drift checks, `@budget(max_heap_allocs: 0)` UI hot paths, headless inspection & shrinkable deterministic simulations, sandboxed Wasm plugins, `std.hot` reload, and mechanical repo guardrails |
| `python-development` | Python standards with fully statically typed code — `Any` is forbidden — verified mechanically by `ty` + `ruff` + `pytest` through `uv`, with a type-first ladder for encoding bugs and invariants as structure. Bundles `scripts/check.sh` (the verification gate) and `references/` for `uv`, `pytest`, and tool config |
| `pyspark-testing` | Spark test suite structure and speed: tier pyramid, tuned conftest fixture (Delta, xdist, deterministic), Delta discipline, warm-JVM Spark Connect option, slow-test playbook. `disable-model-invocation: true` |

### `poteto`

Source: [pstack — poteto (Lauren Tan)](https://github.com/cursor/plugins/tree/main/pstack), MIT. Ported to work with any coding agent: tool-specific spawn syntax, model slugs, and session paths are replaced by the capability they stood for.

| Skill | Description |
| :--- | :--- |
| `no-comments` | Strip comments from a diff before review with a separate comment-hating reviewer (Comment Sicko, `agents/comment-sicko.md`), audit its report, fix accepted flags at the root, and encode `do not remove` constraints as types, tests, runtime checks, or CI lints. Falls back to self-review, marked `self-reviewed`, when no subagent can be spawned. `disable-model-invocation: true` |
| `no-prose` | Audit agent-facing markdown and rules (AGENTS.md, CLAUDE.md, .cursor/rules, skills, architecture docs), replace enforceable claims with code, types, lints, or tests, delete dead prose, and prune survivors by a 3-arm blinded ablation. Bundles `references/blinded-ablation.md`. `disable-model-invocation: true` |

## Usage

```bash
# Install an entire subset
npx skills add qapquiz/skillbook/<subset> --skill '*'

# Install specific skill(s)
npx skills add qapquiz/skillbook/<subset> --skill <skill>

# Preview skills in a subset
npx skills add qapquiz/skillbook/<subset> --list
```

Add `-g` to install globally. Use `./<subset>` instead of `qapquiz/skillbook/<subset>` to test locally.

## License

Original content (the `me` subset and the repository itself) is MIT, Copyright (c) 2026 qapquiz; see [LICENSE](LICENSE). Ported subsets keep their source's terms: `poteto` is MIT, Copyright (c) 2026 Lauren Tan, with the upstream notice preserved in [poteto/LICENSE](poteto/LICENSE). For `dodo` and `kitlangton`, see the source linked under each subset.
