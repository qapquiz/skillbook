# skillbook

A multi-subset repository of Agent Skills compatible with [`npx skills`](https://github.com/vercel-labs/skills).

## Subsets

### `kitlangton`

Mirrored from [Skills — Kit Langton](https://skills.kitlangton.com/) (`https://skills.kitlangton.com/llms.txt`).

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

| Skill | Description |
| :--- | :--- |
| `dodo-talk` | Respond using ASD-STE100 Simplified Technical English and BLUF, with SBAR for handovers and status updates (`disable-model-invocation: true`) |

## Usage

```bash
# Preview skills in a subset
npx skills add qapquiz/skillbook/kitlangton --list
npx skills add qapquiz/skillbook/dodo --list

# Install an entire subset
npx skills add qapquiz/skillbook/kitlangton --skill '*'
npx skills add qapquiz/skillbook/dodo --skill '*'

# Install specific skills from a subset
npx skills add qapquiz/skillbook/kitlangton --skill simplify api-design
npx skills add qapquiz/skillbook/dodo --skill dodo-talk

# Install globally
npx skills add qapquiz/skillbook/kitlangton --skill '*' -g
```

Or test locally from this repo:

```bash
npx skills add ./kitlangton --list
npx skills add ./kitlangton --skill simplify
```
