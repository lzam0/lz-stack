# LZ Stack

A four-agent development pipeline for [Claude Code](https://docs.anthropic.com/en/docs/claude-code), plus a safety hook that catches destructive shell commands.

You describe a feature. A **planner** asks you the questions that matter and writes a plan with checkable verification items. An **implementer** builds it with tests. A **reviewer** re-runs your checks, audits the plan item by item, and blocks only on bugs it can prove. An **orchestrator** runs the whole loop and asks for your approval at two points: before any code is written, and before anything is merged.

| Agent | Codename | Model | Role |
|---|---|---|---|
| Orchestrator | `optimus-prime` | Opus | Runs the pipeline, talks to you, owns the fix-cycle cap, merges |
| Planner | `ratchet-roadmap-planner` | Opus | Asks clarifying questions, writes the plan and its verification items |
| Implementer | `bumblebee-fix-agent` | Sonnet | Builds the plan with tests; fixes review findings with regression tests |
| Reviewer | `megatron-code-reviewer` | Opus | Re-runs checks, audits plan completion and gate integrity, proves every blocking finding |

---

## Contents

- [The workflow at a glance](#the-workflow-at-a-glance)
- [Who talks to whom](#who-talks-to-whom)
- [Pipeline stages](#pipeline-stages)
- [How the reviewer decides](#how-the-reviewer-decides)
- [The destructive-command guard](#the-destructive-command-guard)
- [Install on a new machine](#install-on-a-new-machine)
- [Using it](#using-it)
- [What it writes into your project](#what-it-writes-into-your-project)
- [Design principles](#design-principles)
- [Repository layout](#repository-layout)
- [Known limitations](#known-limitations)
- [Credits](#credits)

---

## The workflow at a glance

```mermaid
flowchart TD
    U([You: build feature X]) --> PF[optimus-prime<br/>pre-flight checks]
    PF --> Q[ratchet<br/>QUESTIONS mode]
    Q -->|clarifying questions| ASK1{{optimus-prime asks you}}
    ASK1 -->|your answers| P[ratchet<br/>PLAN mode]
    P --> G1{GATE 1<br/>approve plan?}
    G1 -->|revise| P
    G1 -->|abort| IDLE([idle])
    G1 -->|approve| BR[create feature branch<br/>record base branch]
    BR --> IMP[bumblebee<br/>IMPLEMENT + tests]
    IMP --> REV[megatron<br/>review]
    REV -->|CHANGES_REQUIRED<br/>fix cycles under 3| FIX[bumblebee<br/>FIX + regression tests]
    FIX --> REV
    REV -->|NEEDS_DECISION| DEC{{optimus-prime asks you}}
    DEC -->|code change needed| FIX
    DEC -->|decision only| REV
    REV -->|CHANGES_REQUIRED<br/>after 3 fix cycles| ESC{{escalate to you:<br/>continue / manual / abort}}
    ESC -->|continue| FIX
    REV -->|APPROVED| SYNC[merge latest base into branch<br/>re-review if base moved]
    SYNC --> G2{GATE 2<br/>approve merge?}
    G2 -->|complete| MERGE([merged into base<br/>branch deleted])
    G2 -->|hold| HOLD([branch kept open])

    classDef gate fill:#fde68a,stroke:#b45309,color:#000
    classDef you fill:#bfdbfe,stroke:#1d4ed8,color:#000
    classDef agent fill:#e5e7eb,stroke:#374151,color:#000
    class G1,G2 gate
    class ASK1,DEC,ESC you
    class Q,P,IMP,REV,FIX,PF,BR,SYNC agent
```

**Yellow** = approval gates. **Blue** = optimus-prime stops and asks you. Everything else runs on its own.

Two numbers to remember:
- **2 gates**: plan approval and merge approval. Nothing is coded before the first; nothing lands before the second.
- **3 fix cycles**: if the reviewer still has blocking findings after three rounds of fixes, the pipeline stops and hands the decision to you.

---

## Who talks to whom

Subagents in Claude Code cannot talk to you and cannot start other subagents. So **optimus-prime runs as your main session**, relays every question, and the agents pass work to each other through files in `.claude/comms/`.

```mermaid
sequenceDiagram
    autonumber
    actor You
    participant O as optimus-prime<br/>(main session)
    participant R as ratchet<br/>(planner)
    participant B as bumblebee<br/>(implementer)
    participant M as megatron<br/>(reviewer)

    You->>O: build feature X
    O->>R: MODE: QUESTIONS
    R-->>O: up to 6 questions with recommended answers
    O->>You: asks the questions
    You-->>O: answers
    O->>R: MODE: PLAN + your answers
    R-->>O: plan file path + summary
    O->>You: GATE 1 - approve the plan?
    You-->>O: approve
    O->>B: MODE: IMPLEMENT + plan path
    B-->>O: commits + implementer-to-reviewer.md
    O->>M: REVIEW_TYPE: FULL
    M-->>O: reviewer-report.md (verdict)
    alt CHANGES_REQUIRED
        O->>B: MODE: FIX + reviewer-to-implementer.md
        B-->>O: fix commits + regression tests
        O->>M: REVIEW_TYPE: RE-REVIEW
        M-->>O: new verdict
    else NEEDS_DECISION
        O->>You: architecture or weakened-test question
        You-->>O: decision (saved to state and plan)
    end
    O->>You: GATE 2 - merge?
    You-->>O: complete
    O->>O: merge --no-ff into base, delete branch
```

---

## Pipeline stages

`optimus-prime` keeps `.claude/comms/pipeline-state.json` current, so a run can be resumed after an interruption.

```mermaid
stateDiagram-v2
    [*] --> idle
    idle --> planning: new request
    planning --> awaiting_plan_approval: plan written
    awaiting_plan_approval --> planning: revise
    awaiting_plan_approval --> idle: abort
    awaiting_plan_approval --> implementing: approve (GATE 1)
    implementing --> reviewing
    reviewing --> fixing: CHANGES_REQUIRED
    fixing --> reviewing
    reviewing --> awaiting_decision: NEEDS_DECISION
    awaiting_decision --> fixing: needs code change
    awaiting_decision --> reviewing: decision only
    reviewing --> blocked: 3 fix cycles used
    blocked --> fixing: continue
    blocked --> idle: abort / manual
    reviewing --> awaiting_completion: APPROVED
    awaiting_completion --> idle: merged / held (GATE 2)
```

---

## How the reviewer decides

megatron never edits code. On every run it works through the same steps:

```mermaid
flowchart LR
    S1[1. Scope<br/>diff vs base] --> S2[2. Re-run checks<br/>typecheck, lint,<br/>tests, build]
    S2 --> S3[3. Plan audit<br/>every goal and V-item:<br/>DONE / PARTIAL / NOT DONE]
    S3 --> S4[4. Gate integrity<br/>skipped tests, ignores,<br/>raised timeouts]
    S4 --> S5[5. Defect review<br/>security, races, injection,<br/>LLM output, enums]
    S5 --> S6[6. Evidence gate<br/>prove it or drop it]
    S6 --> S7{7. Verdict}
    S7 -->|open decision| ND[NEEDS_DECISION]
    S7 -->|blocker, major,<br/>unfinished plan item,<br/>or failing check| CR[CHANGES_REQUIRED]
    S7 -->|none of those| AP[APPROVED]
```

### The evidence gate

A finding can block only when **all four** hold. Anything else is dropped or kept as a non-blocking NIT.

```mermaid
flowchart TD
    F[Candidate finding] --> A{Exact path:line<br/>for bug and callers?}
    A -->|no| DROP[Drop, or NIT marked unverified]
    A -->|yes| B{Quote re-read<br/>on disk matches?}
    B -->|no| DROP
    B -->|yes| C{Concrete trigger and<br/>step-by-step trace<br/>to the failure?}
    C -->|no| DROP
    C -->|yes| D{Callers, guards, schemas read,<br/>nothing already prevents it?}
    D -->|no| DROP
    D -->|yes| SEV{Impact}
    SEV -->|security hole, data loss,<br/>secret leak, main-path crash| BL[BLOCKER]
    SEV -->|reachable edge-case bug,<br/>swallowed error| MJ[MAJOR]
```

### Severity model

| Severity | Meaning | Blocks? | Goes to |
|---|---|---|---|
| **BLOCKER** | Proven defect, severe impact | Yes | bumblebee |
| **MAJOR** | Proven defect, limited impact | Yes | bumblebee |
| **DECISION** | Architecture trade-off, or a test/check that was weakened | Until you decide | you |
| **NIT** | Style, naming, `any` without a traced failure, unproven suspicion | No | listed only |

Never allowed to block: "what if a future caller…" speculation, style and naming, null-checks the types already guard, restrictions with no concrete harm, and duplicate findings with the same root cause.

### Gate integrity

A *gate* is anything that would have made the change fail: a test, assertion, snapshot, threshold, timeout, lint rule, type check or CI step. AI implementers under pressure tend to weaken gates to get green, so:

- bumblebee is forbidden from skipping or loosening a gate. If it thinks one is wrong, it stops and asks.
- megatron scans every diff for `.skip`, `@ts-ignore`, `eslint-disable`, `# type: ignore`, raised timeouts, empty `catch {}` and tests that cannot fail.
- Every unjustified relaxation goes to **you** as a DECISION: revert it, keep it (with a reason), or change it. It is never auto-fixed.

---

## The destructive-command guard

`hooks/destructive-guard.py` runs before every Bash command Claude Code executes. It splits chained commands (`&&`, `;`, `|`, `bash -c "..."`, `sudo`, `xargs`) and checks each part.

```mermaid
flowchart TD
    C[Bash command] --> SPLIT[Split into segments<br/>unwrap sudo, env, bash -c]
    SPLIT --> H{Catastrophic?}
    H -->|yes| DENY[DENY<br/>command never runs]
    H -->|no| R{Destructive?}
    R -->|yes| ASKU[ASK<br/>you confirm or cancel]
    R -->|no| RUN[Runs normally]
```

| Decision | Examples |
|---|---|
| **Deny** | `rm -rf /`, `rm -rf ~`, `rm -rf .`, `rm -rf ~/.ssh`; force-push to `main`, `master` or the default branch; `dd of=/dev/disk…`, `mkfs`, `diskutil erase…` |
| **Ask** | `rm -r` of anything that is not scratch; `rm` outside the project; `find -delete`; `rsync --delete`; `git push -f` / `--force-with-lease` to a feature branch; remote branch delete; `git reset --hard`; `git clean -f`; `git checkout -- <path>`; `git restore`; `git branch -D`; `git stash drop/clear`; history rewrites; SQL `DROP` / `TRUNCATE` / `DELETE` without `WHERE`; `prisma migrate reset`, `supabase db reset`, `dropdb`, Redis `FLUSHALL`; `terraform destroy`, `kubectl delete`, `docker … prune`, cloud CLI deletes |
| **Allowed** | Everything else, including `rm -rf node_modules dist .next build`, anything under `/tmp`, `git push origin main`, `git branch -d`, `git reset --soft` |

The hook fails open: if it crashes, the command falls through to Claude Code's normal permission flow.

---

## Install on a new machine

Requirements: [Claude Code](https://docs.anthropic.com/en/docs/claude-code), `git`, `python3`, and the [GitHub CLI](https://cli.github.com/) (to clone a private repo).

```bash
gh repo clone lzam0/lz-stack ~/Developer/lz-stack
cd ~/Developer/lz-stack
./install.sh
```

`install.sh`:
1. Symlinks the agents into `~/.claude/agents/`, the protocol into `~/.claude/docs/`, and the guard into `~/.claude/hooks/`.
2. Backs up any existing file it would replace to `~/.claude/backups/lz-stack-<timestamp>/`.
3. Adds the guard hook to `~/.claude/settings.json` without touching your other settings (backed up first).

Because the files are symlinks, editing them anywhere edits this repo. To sync a machine, `git pull`. To share a change, commit and push.

| Command | What it does |
|---|---|
| `./install.sh` | Install or repair (safe to re-run) |
| `./install.sh --no-hook` | Install the agents without the guard hook |
| `./install.sh --uninstall` | Remove the symlinks and the hook entry |

---

## Using it

Start the orchestrator as your **main** Claude Code session, inside the project you want to change:

```bash
cd path/to/your-project
claude --agent optimus-prime
```

Then describe the feature: `build a password reset flow with email links`.

Before you start:
- The working tree must be clean. optimus-prime will not stash or discard your changes.
- Run it from the branch you want to merge into (usually `main`). That branch is recorded as the base at Gate 1.

You can also use the agents on their own from any session, for example asking for a review with `megatron-code-reviewer` on an existing branch.

---

## What it writes into your project

```
your-project/
└── .claude/
    ├── plans/<feature>.md                 # the plan (or .claude/roadmap/ if that folder exists)
    └── comms/
        ├── pipeline-state.json            # stage, branch, base branch, iteration, your decisions
        ├── handoffs/<branch-slug>/
        │   ├── orchestrator-to-implementer.md
        │   ├── implementer-to-reviewer.md
        │   ├── reviewer-to-implementer.md
        │   └── reviewer-report.md
        └── errors/                        # written when the pipeline is blocked
```

Add `.claude/comms/` to the project's `.gitignore` if you don't want pipeline chatter committed. Plans are worth keeping.

---

## Design principles

1. **One voice.** Only optimus-prime talks to you, counts fix cycles, and sends notifications.
2. **Claims need evidence.** A check is "passed" only with the command and exit code. A check that didn't run is `NOT RUN (reason)`, never a pass.
3. **Never weaken a gate to get green.** Weakened tests and checks go to you, not back to the implementer.
4. **Block only on proven bugs.** Speculative findings waste fix cycles, so the reviewer drops what it can't trace.
5. **The plan is a contract.** Every goal maps to a numbered verification item; the reviewer checks each one off.
6. **Every bug fix comes with a regression test** that fails before the fix and passes after.
7. **No AI attribution** in commits or merge messages.

The full rules live in [`docs/agent-protocol.md`](docs/agent-protocol.md), which every agent reads at startup.

---

## Repository layout

```
lz-stack/
├── agents/
│   ├── orchestrator.md        # optimus-prime
│   ├── planner.md             # ratchet-roadmap-planner
│   ├── implementer.md         # bumblebee-fix-agent
│   └── reviewer.md            # megatron-code-reviewer
├── docs/
│   └── agent-protocol.md      # shared rules, state schema, handoff formats, severity model
├── hooks/
│   └── destructive-guard.py   # PreToolUse guard for Bash
├── install.sh
└── README.md
```

---

## Known limitations

- **Not yet proven end to end.** The agents were rewritten in December 2026 and need a first real run to confirm the handoffs work as written.
- **"Ask" under bypass-permissions mode.** The guard's hard denies always apply. Whether Claude Code still prompts for an "ask" decision while bypass-permissions mode is on has not been verified. Test it with `git reset --hard HEAD` in a scratch repo.
- **The guard is pattern matching**, not a sandbox. A command built at runtime (for example from a variable) can get past it.
- **Single model family.** The reviewer is one Claude model. A second-model reviewer (for example Codex) would catch more, but needs a second subscription.

---

## Credits

The review evidence gate, gate-integrity checks, plan-completion audit and destructive-command guard are adapted from ideas in [garrytan/gstack](https://github.com/garrytan/gstack) (MIT). The agents, protocol and implementation here are original.
