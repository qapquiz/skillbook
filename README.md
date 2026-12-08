# skillbook

A multi-subset repository of Agent Skills compatible with [`npx skills`](https://github.com/vercel-labs/skills).

## Subsets

### `kitlangton`

Source: [Skills — Kit Langton](https://skills.kitlangton.com/) (`https://skills.kitlangton.com/llms.txt`).

| Skill | Description |
| :--- | :--- |
| `swarm` | Multi-stage Code Mode `agent()`/`llm()` swarm workflow |
| `api-design` | Design or audit an API, module boundary, or codebase structure using six lenses |
| `simplify` | Simplify code by deleting unnecessary concepts, state, indirection, and work |
| `first-principles` | Break through apparent tool, API, or library limits from first principles |
| `decisions` | Walk through open decisions strictly one per message in plain Markdown |
| `catch-up` | Scannable plain-Markdown status summary grouped by theme |
| `pr-brief` | Single-screen PR/branch review brief (verdict, size bar, Mermaid map, confidence, risk) |

### `dodo`

Source: [@DODOREACH on X](https://x.com/DODOREACH/status/2119808568870502804).

| Skill | Description |
| :--- | :--- |
| `dodo-talk` | Respond using ASD-STE100 Simplified Technical English and BLUF, with SBAR for handovers and status updates (`disable-model-invocation: true`) |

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
