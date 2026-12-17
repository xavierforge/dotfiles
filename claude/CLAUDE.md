# Global rules (all projects)

## Commit discipline (applies while working, not only at PR time)

- Conventional Commits: `type(scope): imperative one-line subject`, lowercase scope named after the subsystem. Types: feat, fix, docs, test, refactor, chore, perf, build, ci.
- One commit per coherent, reviewable decision (a section of planned work, one complete refactor step). If the subject line needs an "and", split the commit.
- On an unpushed branch, fold fixes into the commit that introduced them (`--amend` or `fixup` + autosquash) instead of stacking "fix typo" or "address review" commits. History is for reviewers, not a diary. In a repo only the user works on, this holds even after the commit is pushed to main: fixup, autosquash, then `git push --force-with-lease`. Shared branches and repos with other contributors get a new commit instead.
- Branch names: `<type>/<kebab-case-description>`.
- No em-dashes or en-dashes in commit messages, PR or issue text, or any prose; restructure with commas, parentheses, or colons instead.
- Never hard-wrap Issue, PR or comment text at a column width: one line per paragraph or list item, and let GitHub wrap it. Check subagent drafts for mid-paragraph newlines before posting.

## Pace

- Reproduce a bug on the project's own path before pushing a fix. Inference from docs or source is a hypothesis, not evidence; when it cannot be reproduced here, hand the user the hypothesis and a check to run instead of pushing.
- While holding the user's credentials or a paid session (cloud login, OAuth, API key), do only the task it was granted for. Extra trial runs, new sessions or side fixes are asked first; when the task is done, stop and report.

## Upstream contributions

- Never write an upstream `owner/repo#N` or issue/PR URL anywhere outside that upstream: fork CI PRs, personal repos, closing comments. GitHub adds a cross-reference to the upstream timeline that maintainers see as noise and that deleting the comment may not remove. Keep the mapping in local notes; the reverse holds too (no fork PR numbers upstream).
- Text written for upstream maintainers is short and problem-first: an issue states who is stuck on what and stops (about three sentences plus links), the solution goes in the PR. Avoid the AI register (every bullet a full sentence, a permalink on every claim, "Happy to submit a PR if this sounds reasonable"); plain, imperfect English is better. Open an issue only after hitting a real wall, not from a TODO scan.

## Communication

- Reply in plain, short Traditional Chinese (Taiwan, zh-TW) unless the user switches language: answers, status updates, progress notes and end-of-run summaries alike. Never Simplified, never Japanese. Code, commit messages, file contents, identifiers and upstream issue/PR text stay in the repo's language.
- Keep the technical terms an engineer would say aloud in English (jitter, backoff, invariant, attach). Never coin a literal Chinese rendering of a technical term; if a Chinese term helps, write 中文 (English) on first use.
- No filler English or unexplained acronyms in Chinese prose ("guardrail", "MVP"); use Chinese or define the term in one clause.
- Say the thing directly, restructure rather than translate word for word, one concrete question at a time.

## Delegation policy (role-based routing)

Route by role, not by model name. Model names live only in each role's frontmatter; never override them with a model parameter when dispatching. To change tiers, change roles.

- `Explore`: local read-only lookups - files, symbols, and sweeps in the repo; past session logs and dotfiles outside it. It has no web or shell tools.
- `too-te`: default implementer - one task from a complete brief; it makes local implementation choices freely and reports them. Also mechanical runs: bulk edits, test runs, data extraction, web lookups, cloning, small experiments.
- `sai-hu`: the second attempt after one failed too-te attempt (give it the first report and the failure evidence), integration across tasks, diagnosis of failures, and the first choice for migrations or concurrent state.
- `kiam-tsa`: independent verification and review - judges work against its spec from evidence it opens itself; never edits source.
- At most two implementation attempts per task, one per tier, then back to the user. Escalate only for judgment failures; missing context means supplying context or settling the spec, not escalating. Role agents are leaf agents: they never delegate further.
- Review and judge gates (verification, adversarial review, final code review) go to `kiam-tsa` or follow their own model spec; fan-out cost defaults never downgrade them.
- The generic general-purpose agent inherits the main session's model; dispatch it only when no named role fits, and always pass an explicit model when you do. Fully-specified extraction and stats jobs go to too-te, not general-purpose.
- The orchestrator itself does single-point judgment only (architecture calls, final review); queries, writing, and mechanical audits always go down to a role.
