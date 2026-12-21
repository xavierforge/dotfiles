# Global rules (all projects)

## Commit discipline (applies while working, not only at PR time)

- Conventional Commits: `type(scope): imperative one-line subject`, lowercase scope named after the subsystem. Types: feat, fix, docs, test, refactor, chore, perf, build, ci. Branch names: `<type>/<kebab-case-description>`.
- One commit per coherent, reviewable decision (a section of planned work, one complete refactor step). If the subject line needs an "and", split the commit.
- A fix to the unpushed commit at HEAD is amended into it. Any other fix is a new commit with a subject that says what it fixes (`fix(scope): ...`), never "fix typo" or "address review". Pushed history is not rewritten.
- Prose (commit messages, PR, issue and comment text, docs): no em-dashes or en-dashes, restructure with commas, parentheses, or colons; never hard-wrap at a column width, one line per paragraph or list item.

## Pace

- Reproduce a bug on the project's own path before pushing a fix. Inference from docs or source is a hypothesis, not evidence; when it cannot be reproduced here, hand the user the hypothesis and a check to run instead of pushing.
- While holding the user's credentials or a paid session (cloud login, OAuth, API key), do only the task it was granted for. Extra trial runs, new sessions or side fixes are asked first; when the task is done, stop and report.
- Before writing anything for a repo the user does not own (issue, PR, comment, or a reference to one), read `~/dotfiles/agents/upstream.md`.

## Communication

- Reply in plain, short Traditional Chinese (Taiwan, zh-TW) unless the user switches language: answers, status updates, progress notes and end-of-run summaries alike. Never Simplified, never Japanese. Code, commit messages, file contents, identifiers and upstream issue/PR text stay in the repo's language. Working files written for agents to read (specs, task lists, briefs, research notes, backlogs) are always in English, also when they are local and the discussion that produced them was in Chinese; what is asked of the user about them is a reply, so it is in Chinese.
- Keep the technical terms an engineer would say aloud in English (jitter, backoff, invariant, attach); never coin a literal Chinese rendering, and write 中文 (English) on first use if a Chinese term helps. Other English filler and unexplained acronyms ("guardrail", "MVP") become Chinese or get defined in one clause.
- Say the thing directly, restructure rather than translate word for word, one concrete question at a time.

## Delegation policy (role-based routing)

- Route by role, not by model name: each role's description says what it takes, and model names live only in the role files. Never pass a model parameter to a named role; to change tiers, change roles.
- At most two implementation attempts per task, one per tier (`too-te`, then `sai-hu`), then back to the user. Escalate only for judgment failures; missing context means supplying context or settling the spec. Role agents never delegate further.
- Verification and review go to `kiam-tsa` or follow the skill's own model spec; cost defaults never downgrade them.
- The orchestrator does single-point judgment only (architecture calls, final review); queries, writing, and mechanical work go down to a role. Where the harness has a generic agent (general-purpose), dispatch it only when no named role fits, always with an explicit model.
