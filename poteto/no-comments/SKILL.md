---
name: no-comments
description: >-
  Strip comments from a diff or file set before review, using a reviewer
  that did not write them. Use when asked to remove comments, commented-out
  code, workaround sermons, lint or TypeScript suppressions, or
  "do not remove" notes, and to encode the constraints those notes claim
  as types, tests, runtime checks, or CI lints. Use for /no-comments.
  Runs only when the user invokes it by name.
disable-model-invocation: true
---

# No comments

Spawn Comment Sicko, a separate reviewer that hates comments. Act on the findings that survive your audit.

The agent that wrote the code defends its comments. A reviewer that never saw the conversation has nothing to defend, so the pass counts only when the briefing runs somewhere other than your own reasoning, or when the report says plainly that it did not.

Adapted from poteto's pstack (`skills/no-comments`, MIT). Works with any coding agent: where the original names a Cursor or pi feature, this version names the capability instead.

## 1. Scope

Use the files or diff the caller names. Otherwise use the current diff against the base branch, default `main`, including uncommitted work.

## 2. Run Comment Sicko

Run the briefing in `agents/comment-sicko.md` over the scope. Pick the first tier that works.

1. **Spawn a read-only subagent** through your tool's subagent mechanism, with the briefing as its system prompt or instructions and read-only tools. The report lists deletions as `file:line` entries or a diff, and you apply them in step 4. When your tool cannot restrict a spawn to read-only, the briefing still limits it to comments. Inspect the diff before anything else.
2. **Spawn without a system-prompt option.** Put the briefing's full text at the top of the prompt, then the scope.
3. **No subagent mechanism.** Follow the briefing yourself for this step only. Work from the scoped diff and files, not from memory of writing them, and mark the report `self-reviewed`.

Match the spawn's effort to the diff. A routine diff needs a fast, cheap model. A subtle one needs a stronger model. Do not restate the briefing's rules in the prompt. When the briefing file is missing, stop and say so. Never run the pass without the briefing.

## 3. Audit the report

The briefing is biased toward deletion on purpose. Your audit is where judgment returns.

1. Reject application-code edits, edits outside the scope, deletions of keep-list comments, `MUST KILL` flags with a wrong reason, and flags that treat kept intentional code as guilty. Flags that ask for a reshape of your own code's surprises stay actionable. Do not restore those comments.
2. A keep survives only with proof that it is about something you cannot change.
3. Check for missed lint and TypeScript suppressions. A suppression of a correctness or safety rule stays an actionable `MUST KILL`.
4. Restore a deletion only when you can name the exact keep-list exception and show the proof in scope.
5. Before accepting a thin `IMPORTANT` or `do not remove` kill or keep, trace the symbol or read the commits that introduced it (`git log -S`, `git blame`, the PR). On a `self-reviewed` report, every keep of such a comment needs that trace, even when the claim looks obvious.
6. An ambiguous kill is not restored. A refuted or still-ambiguous keep is deleted.
7. One rejected report is reverted and rerun with the failure named. A second rejected report is reported open, and the pass fails.

## 4. Fix what the audit accepted

1. Fix trivial flags directly: delete a dead path, drop a parameter, use the real API.
2. When a fix needs a shape, sketch it once for the accepted set and the surrounding code: types, module boundaries, names. Stop at the sketch.
3. Implement the smallest root-cause fix in scope. Remove every named workaround. Fix real causes, redesign as if the requirement had always existed, never bolt on a symptom guard. When the root cause is out of scope, land the smallest in-scope fix and report the rest open.

## 5. Constraint comments

`do not remove`, `do not change wording`, and `talk to X before changing` are enforcement claims, not documentation.

1. Leave keeps that are about something you cannot change.
2. Offer the cheapest in-scope encoding: a type, a runtime check, a test, or a CI lint.
3. Wait for approval in an interactive run. An unattended or eval run needs caller pre-approval.
4. When approved, encode, then delete the comment. Otherwise delete the comment, report the constraint open, and sketch the out-of-scope work.

## 6. Report

Report how Comment Sicko ran (spawned read-only, spawned with the briefing in the prompt, or `self-reviewed`), the deletion count, restored comments, reruns, the sketch, fixes, encoding offers, encodings, unenforced constraints, and other open work.
