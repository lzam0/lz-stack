# Agent Communication Protocol

How the Autobots pipeline (optimus-prime → ratchet → bumblebee → megatron) shares state. Every agent reads this file at startup.

## Core Rules

1. **optimus-prime is the only agent that talks to the user.** Subagents cannot ask the user questions. A subagent that needs a decision returns it in its final report; the orchestrator asks the user and re-spawns the agent with the answer.
2. **optimus-prime must run as the main session** (`claude --agent optimus-prime`). Subagents cannot spawn subagents, so an orchestrator started through the Agent tool cannot run the pipeline.
3. **optimus-prime owns the iteration counter, the cap, escalation, and notifications.** Other agents never increment `iteration`, never enforce the cap, and never send notifications.
4. **Claims need evidence.** "PASS" means a command was run and exited 0, and the report includes the command. A check that was not run is reported as `NOT RUN (<reason>)`, never as a pass.
5. **Gates are never weakened to get green.** No agent removes, skips or loosens a test, assertion, threshold, timeout, lint rule or type check to make a failure go away. If a gate looks wrong, report it as a decision for the user.

## Token Budget Rules

- Handoffs contain short summaries, changed file paths, commands run with exit codes, and blockers — not full file contents.
- Link to the plan file instead of pasting the plan.
- Include log excerpts only when needed to fix a failure: command, exit code, relevant file:line errors.
- Overwrite handoffs on each iteration. The state file tracks the iteration count.

---

## Pipeline Overview

```
User request
    │
    ▼
optimus-prime — pre-flight
    │
    ▼
ratchet (QUESTIONS mode) ──► optimus-prime asks the user
    │
    ▼
ratchet (PLAN mode) ──► User approves plan ◄── GATE 1
    │
    ▼
bumblebee (IMPLEMENT)
    │
    ▼
megatron ──► CHANGES_REQUIRED ──► bumblebee (FIX) ──► megatron   (max 3 fix cycles)
    │      └► NEEDS_DECISION ──► optimus-prime asks the user ──► route
    ▼
APPROVED ──► User approves completion ◄── GATE 2
```

---

## Directory Structure

All comms files live relative to the project root. The orchestrator creates them on first run.

```
.claude/comms/
  pipeline-state.json          — current stage, branch, base branch, iteration
  handoffs/<branch-slug>/      — structured handoff files between agents
  errors/                      — escalation files (written by optimus-prime only)
.claude/plans/<slug>.md        — plan files (or .claude/roadmap/ if that exists)
```

**Branch slug:** replace `/` with `-` (e.g. `feature/auth-flow` → `feature-auth-flow`).

---

## State File

**Location:** `.claude/comms/pipeline-state.json`

```json
{
  "branch": "feature/my-feature",
  "base_branch": "main",
  "plan_path": ".claude/plans/my-feature.md",
  "stage": "idle | planning | awaiting-plan-approval | implementing | reviewing | fixing | awaiting-decision | awaiting-completion | blocked | error",
  "active_agent": "orchestrator | planner | implementer | reviewer",
  "iteration": 0,
  "decisions": [],
  "updated_at": "2026-07-16T10:00:00Z",
  "summary": "One-line status"
}
```

- `base_branch` is recorded at Gate 1, before the feature branch is created. Every diff in the pipeline is taken against it.
- `iteration` counts completed fix cycles (bumblebee FIX runs). It starts at 0 and only optimus-prime changes it.
- `decisions` holds user answers to NEEDS_DECISION items: `{ "id": "R-003", "decision": "keep | revert | change", "note": "..." }`. Agents read it so a decided item is not raised again.
- Subagents update only `active_agent`, `stage` (to their own stage), `updated_at` and `summary`.

### Stage Transitions

| Stage | Set by | Next stage |
|---|---|---|
| `idle` | orchestrator on startup or completion | `planning` |
| `planning` | orchestrator when spawning ratchet | `awaiting-plan-approval` |
| `awaiting-plan-approval` | orchestrator after ratchet returns a plan | `implementing` (approved) or `idle` (aborted) |
| `implementing` | orchestrator when spawning bumblebee | `reviewing` |
| `reviewing` | orchestrator when spawning megatron | `awaiting-completion`, `fixing` or `awaiting-decision` |
| `fixing` | orchestrator when spawning bumblebee in FIX mode | `reviewing` |
| `awaiting-decision` | orchestrator on NEEDS_DECISION | `fixing`, `reviewing` or `awaiting-completion` |
| `awaiting-completion` | orchestrator after APPROVED | `idle` |
| `blocked` | orchestrator on iteration cap | user decides |
| `error` | any agent on unrecoverable error | user decides |

---

## Severity Model (used by megatron, read by everyone)

A finding **blocks** only if it would fail a test, break production, lose or corrupt data, leak secrets, or open a security hole — and it passes the Evidence Gate.

| Severity | Meaning | Blocks? | Routed to |
|---|---|---|---|
| `BLOCKER` | Verified defect with severe impact: security hole, data loss/corruption, secret leak, crash or wrong result on a main path | Yes | bumblebee |
| `MAJOR` | Verified defect with limited impact: wrong result on a reachable edge case, swallowed error, unhandled reachable failure | Yes | bumblebee |
| `DECISION` | Needs the user: design-level trade-off (architecture), or a gate relaxation (see Gate Integrity) | Until decided | user via optimus-prime |
| `NIT` | Real but non-blocking: style, naming, minor cleanup, `any` without a traced failure, unverified suspicion | No | listed only |

**Evidence Gate — a finding may be BLOCKER or MAJOR only when all four hold:**

1. Exact `path:line` for the bug site and every affected caller or consumer.
2. A verbatim quote of that line, re-read on disk.
3. A concrete reachable trigger (input, state or call sequence) and a step-by-step trace to the failure.
4. Callers, validators, type guards, middleware and schemas were read and nothing already prevents it.

A finding that fails any of the four is dropped or downgraded to `NIT` with the note `unverified`.

---

## Handoff Files

Each handoff is written by the outgoing agent, named `<from>-to-<to>.md`, and overwritten on each iteration.

### orchestrator → implementer

File: `handoffs/<branch-slug>/orchestrator-to-implementer.md`

```markdown
# Implementation Brief: Orchestrator → Implementer
**Branch:** [branch]   **Base:** [base_branch]
**Date:** [YYYY-MM-DD]
**Mode:** IMPLEMENT

## Feature
[One-paragraph summary]

## Plan
Plan file: [path]
- [5–10 bullets: scope, key files, security constraints, non-goals]

## Verification Items
[List the plan's V-IDs. Every V-item marked `test` must get an automated test.]

## User Decisions
[Any decisions already made, or "None"]
```

### orchestrator → implementer (fix mode)

File: `handoffs/<branch-slug>/orchestrator-to-implementer.md`

```markdown
# Fix Brief: Orchestrator → Implementer
**Branch:** [branch]   **Base:** [base_branch]
**Iteration:** [N]
**Mode:** FIX

## Findings to Fix
See `handoffs/<branch-slug>/reviewer-to-implementer.md` — fix every BLOCKER and MAJOR.

## User Decisions
[DECISION items the user settled, with what to do for each]
```

### implementer → reviewer

File: `handoffs/<branch-slug>/implementer-to-reviewer.md`

```markdown
# Implementation Handoff: Implementer → Reviewer
**Branch:** [branch]   **Base:** [base_branch]
**Date:** [YYYY-MM-DD]
**Iteration:** [N]
**Commits:** [first-sha..last-sha]

## Files Changed
[Every file created or modified, one line each]

## Plan Coverage
| Plan item / V-ID | Status | Where |
|---|---|---|
| V-1 | DONE — test `path/to.test.ts` | `src/...` |

## Regression Tests (fix mode)
| Finding | Test that fails before the fix and passes after |
|---|---|

## Gate Changes
[Any test, assertion, threshold, lint or type-check config touched, and why. "None" if none.]

## Checks Run
| Command | Exit code |
|---|---|
| `npx tsc --noEmit` | 0 |

## Deviations from Plan
[Anything that differs, or "None"]

## Notes for Reviewer
[Edge cases, tricky logic, known gaps]
```

### reviewer → implementer (on CHANGES_REQUIRED)

File: `handoffs/<branch-slug>/reviewer-to-implementer.md`

```markdown
# Review Handoff: Reviewer → Implementer
**Branch:** [branch]   **Iteration:** [N]

## BLOCKERs
| ID | Location | Trigger → failure | Suggested fix |
|---|---|---|---|
| R-001 | `src/a.ts:42` (also `src/b.ts:18`) | [input] → [trace] → [failure] | [fix] |

## MAJORs
| ID | Location | Trigger → failure | Suggested fix |
|---|---|---|---|

## Plan Items Not Done
| Plan item / V-ID | Status | What is missing |
|---|---|---|

## NITs (optional, fix only if trivial and in a file you are already editing)
| ID | Location | Note |
|---|---|---|

## Scope Fence
[Files the implementer must NOT modify beyond fixing the above]
```

### reviewer → orchestrator (every run)

File: `handoffs/<branch-slug>/reviewer-report.md`

```markdown
# Review Report: Reviewer → Orchestrator
**Branch:** [branch]   **Base:** [base_branch]   **Head:** [sha]
**Iteration:** [N]
**Verdict:** APPROVED | CHANGES_REQUIRED | NEEDS_DECISION

## Summary
X BLOCKER | Y MAJOR | Z DECISION | N NIT

## Checks Re-run by Reviewer
| Command | Exit code |
|---|---|

## Plan Completion
X DONE | Y PARTIAL | Z NOT DONE | scope drift: [none | list]

## Decisions Needed
| ID | Kind (architecture / gate) | Location | Question | Options | Recommendation |
|---|---|---|---|---|---|

## Remaining NITs
[Non-blocking items]
```

---

## Error Escalation

Only optimus-prime writes error files: `errors/<YYYY-MM-DD>-<short-slug>.md`. A subagent that hits an unrecoverable error stops, sets `stage` to `error` with a one-line `summary`, and explains it in its final report.

```markdown
# Error: [agent] — [short description]
**Agent:** [orchestrator | planner | implementer | reviewer]
**Branch:** [branch]
**Date:** [YYYY-MM-DD HH:MM]
**Severity:** FATAL | BLOCKED | NEEDS-DECISION

## What Happened
## Last Successful Step
## What Is Needed to Unblock
```

---

## Notifications

optimus-prime sends a PushNotification when the run starts, at each gate or decision that needs the user, on block or error, and when the run ends. Subagents do not send notifications.

---

## Agent Startup Checklist (subagents)

1. Read this file.
2. Read `.claude/comms/pipeline-state.json` — note `branch`, `base_branch`, `plan_path`, `iteration`, `decisions`.
3. Read your incoming handoff file if one exists.
4. Update `pipeline-state.json`: `active_agent`, `stage`, `updated_at`.

## Agent Shutdown Checklist (subagents)

1. Write your outgoing handoff file.
2. Update `pipeline-state.json`: `updated_at` and a one-line `summary`. Leave stage routing to the orchestrator.
3. Return your report as your final output, ending with the status line your agent file specifies.
