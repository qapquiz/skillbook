---
name: no-prose
description: >-
  Audit the markdown and rules that coding agents read (AGENTS.md,
  CLAUDE.md, .cursor/rules, skill directories, architecture docs), replace
  enforceable claims with code, types, lints, or tests, delete dead prose,
  and prune what survives by a blinded ablation. Use when asked to cut
  agent-facing bloat, shrink AGENTS.md or CLAUDE.md, or check whether a
  skill or rule file still earns its tokens. Use for /no-prose.
  Runs only when the user invokes it by name.
disable-model-invocation: true
---

# No prose

Audit the unstructured text that agents read, replace enforceable rules with executable checks, and keep only prose that proves its value under blinded ablation. The default is deletion. Only prose that nothing can encode, and that measurably helps, stays.

Agent-facing prose has a higher bar than human prose. An unhelpful sentence becomes an instruction some future agent follows.

Adapted from poteto's pstack (`skills/no-prose`, MIT). Works with any coding agent.

## 1. Inventory and classify

Scope defaults to the repository root, or to the directories and files the caller names.

1. List every unstructured agent-facing file in scope: the instruction files your tools read (`AGENTS.md`, `CLAUDE.md`, `.cursor/rules/**`, `.github/copilot-instructions.md`, `GEMINI.md`), skill directories (`.agents/skills/**`, `.claude/skills/**`, `.cursor/skills/**`), and architecture or spec docs. Include the ones that exist.
2. For a multi-file audit, record each file's byte size and the total before any edit.
3. Classify each individual claim, not whole files, into one of three buckets: restates code or types, mechanically enforceable, or irreducible judgment call.

## 2. Enforce first, delete dead prose

Encode the lesson as a lint, type, metadata flag, runtime check, or script instead of more text. When the fix is structural, use only the structural fix. The instruction is the symptom.

1. Delete claims that restate code, types, package scripts, or rules an existing linter or compiler check already enforces.
2. Convert the remaining enforceable claims into types, typed APIs, lints whose error messages name the replacement, or tests. Prove each new check fails on a real violation. Then delete the replaced prose completely. Never leave the prose beside the check.
3. Never delete an operational, runtime, or security rule on a speculative sketch for code you did not inspect or edit. Keep operational, risk, and policy guardrails until real enforcing code exists and passes.
4. Shrink always-on root files such as `AGENTS.md` and `CLAUDE.md` to the concise survivors that checks cannot catch. Keep task-specific judgment calls in on-demand skills instead of moving them into the root files.

Stop here when zero prose survives, or when the scope is one short file whose only survivors are concise, unencodable operational or policy guardrails. Reply concisely, with no ablation section and no byte-count ceremony. When the caller asked only for an audit, close with a one-line pointer to step 3 for the surviving prose.

## 3. Run a blinded ablation on the survivors

Follow `references/blinded-ablation.md` for blinding and grading hygiene.

1. Pick 1 or 2 representative real tasks from the repository, each with an objective rubric and automated stress or probe tests.
2. Pre-register the prune rule before running any arm. Example: drop the larger text set unless its median beats the smaller set by at least 2 points with no probe regressions.
3. Run 3 fresh isolated replicates per condition, on clean commits that differ only in the text under test:
   - Condition A: the full current instructions and skills.
   - Condition B: domain-only instructions.
   - Condition C: minimal root instructions only, zero skills, zero extra docs.
4. Audit every run for the files it actually opened and for leaks. Distinguish files the agent opened from files that merely sat in its prompt. Flag any cross-condition read of git history, sibling branches, or other runs. When your tool keeps no transcript or session log, mark adherence as unverified rather than assumed.
5. Grade blinded diffs and built artifacts only. Strip branch names, commit SHAs, and agent notes before grading. Score with the automated probe tests plus a judge model from a vendor other than yours, counterbalancing order for pairwise comparisons.

## 4. Report, prune by the rule, encode failures

1. Report the scorecard across A, B, and C: medians, replicate spreads, probe pass rates, and byte sizes before and after.
2. List every doc and skill never opened, every leak or blinding defect, and every case where extra text helped or hurt.
3. Delete every doc, rule, or skill that fails the pre-registered prune rule. Never rationalize keeping prose that missed the bar.
4. Convert every recurring failure mode seen across replicates into a test, type, or lint instead of new prose.
