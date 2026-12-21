# Blinded ablation

You own the experiment design. Plan, blind, run, synthesize. Scale the design to the change: skip full evals for mechanical fixes, and use only the controls that can change the decision.

Adapted from pstack's Eval playbook (`skills/poteto-mode/playbooks/eval.md`, MIT), with tool-specific spawn syntax, model slugs, and session paths replaced by the capability they stood for.

## Non-negotiables for blinding

- No `eval`, `test`, `judge`, `experiment`, `rubric`, `score`, `compare`, `benchmark`, `candidate`, or `arena` in any directory, file, or prompt the candidate sees.
- The candidate prompt looks like an organic user request. State the goal, not the meta.
- No chain-eliciting cues. Do not ask the candidate to list which skills, principles, or files it applied. Ask for design notes generally, and grade chain-following from code shape, not self-report.
- Sanitize directory and slug names. Use project-shaped names a user might pick.
- Do not tell a candidate that other candidates exist.
- The judge can know it is judging, but sees outputs by sanitized label only, never by model name.
- Comparing two variants: one judge scores both sets in a single pass on one scale, blind to which set each output came from. For pairwise judging, swap A/B order across two passes (count order flips as ties) to cancel position bias, and check whether winners are simply longer (verbosity bias).

## Steps

1. **Frame and preregister.** Freeze the variants, tasks, grading checks, exclusion rule, and promote threshold before running. Pair the variant against an unmodified control arm on identical `(task, model)` cells. Add a negative-control task when the edit could over-trigger or bloat unrelated work. For multi-part edits, run an ablation (minimal subset or leave-one-out) so dead clauses do not ride along. Define deterministic behavioral checks first. Write a 3-6 criterion rubric only for subjective dimensions a judge must score, and hold both back from candidates.
2. **Set up sanitized environments.** One working directory per candidate with the variant in place. Plant the context an organic task would have: a project skeleton, the skills the candidate would naturally read.
3. **Author organic prompts.** Use what a user would type. No leakage of what is being measured. Pilot the baseline once to rule out ceiling or floor effects before scaling up.
4. **Spawn N parallel candidates** on different models, each in its own sanitized directory with the same prompt per `(task, model)` cell. Use your tool's subagent mechanism. With none, run the cells one at a time in separate worktrees or clones, each from a fresh session so no cell sees another's context. Run `k >= 2` independent trials per cell when stochastic variance could flip the verdict. Report the spread or `pass^k`, and call gaps inside noise inconclusive. Match each candidate's effort to the job. A candidate that only dispatches, polls, or packs results can run on a cheaper model.
5. **Grade deterministically first, then spawn one blinded judge** from a vendor other than yours. Skip the judge when deterministic checks decide the outcome. The judge sees outputs by sanitized label and the subjective rubric only, never a model name.
6. **Verify manipulation adherence and zero contamination from transcripts, not self-report.** Read each candidate's transcript or session log where your tool keeps one, scoped to that run's own directory or session. Never search across other projects' session stores. That crosses workspace boundaries and reads private chats. Confirm the treatment opened the variant and the control never read sibling variants, git history, or other runs. Grade chain-following from the files really read plus output shape. When no transcript exists, mark adherence unverified. When dropouts or non-adherence occur, report intention-to-treat totals over all assigned runs before any per-protocol slice.
7. **Read every candidate output yourself** end to end. Compare to the judge's verdict. Disagreement means a model is biased or the rubric is ambiguous. When output quality is human-read prose or judgment, include blinded baseline-vs-variant pairs so the operator can judge directly. Synthesize.

## Reply

Variant under test, checks and rubric, per-candidate notes, judge's verdict (if run), blinded pairs (when prose or judgment matters), your synthesis, and a recommendation to promote, trim, or reject the variant.
