# Skill: Architecture Decision Records (ADR)

Use this skill when deciding whether to write an ADR, identifying what kind of decision warrants one, or facilitating the decision-making process before writing the document. The ADR format and template live in @brian-skills/docs/diagrams — this skill covers the reasoning process that precedes the document.

---

## What an ADR is and is not

An ADR is a record of a **significant architectural decision**: what was decided, why, who was involved, and what was considered but rejected. It is not a design document, a tutorial, or a changelog entry.

The value of an ADR is not the document itself — it is the thinking it forces before making the decision, and the institutional memory it creates for the future. A team reading an ADR six months later should understand not just what was decided, but why the alternatives were rejected.

---

## When to write an ADR

Write an ADR when the decision meets any of these criteria:

**Hard to reverse** — undoing it would require significant rework, migration, or coordination across teams. Choosing a database engine, an event format, or a service boundary qualifies. Choosing a variable naming convention does not.

**Debated** — the team (or you alone, after genuine deliberation) considered more than one option. If you debated it, record why you settled where you did.

**Cross-cutting** — the decision affects more than one service or layer. Error handling strategy, authentication approach, logging format, API versioning — these affect everything.

**Departing from convention** — if this project deviates from what is defined in brian-skills, record why. Future maintainers (including yourself) need to know if a deviation was intentional.

**High uncertainty** — you are making the best decision with available information, but you know it might need revisiting. Record the assumptions so you know when to revisit.

### Do NOT write an ADR for:

- Implementation details inside a single service (how a function is structured)
- Decisions that are trivially reversible
- Anything already covered by a brian-skills convention (those are the standing decisions)
- Bug fixes or routine refactors

---

## Decision-making process

Before writing the ADR, run through this process:

### 1. State the problem precisely

One sentence. If you cannot state the problem in one sentence, you do not understand it well enough to decide. The problem statement must describe the situation, not the solution.

Bad: "We need to decide whether to use Kafka or RabbitMQ."
Good: "We need a message broker that supports fan-out to multiple consumers with at-least-once delivery, and the team has no prior Kafka operational experience."

### 2. List the constraints

Non-negotiable constraints narrow the option space before evaluation. List them explicitly:

- Technical constraints (existing stack, language, infrastructure)
- Operational constraints (team expertise, maintenance burden)
- Business constraints (cost, time, compliance)

### 3. Generate options

List every option you considered, including the option of doing nothing. Minimum two, maximum five — if you have more than five, you have not filtered enough.

For each option, state:

- What it is (one sentence)
- Its main advantage for this problem
- Its main disadvantage or risk

### 4. Evaluate against the problem

Apply each option to the specific problem and constraints. Do not evaluate in the abstract — evaluate against _your_ situation. "Kafka is more scalable" is abstract. "Kafka requires a ZooKeeper/KRaft cluster which we do not have operational capacity to run" is concrete.

### 5. Decide

Choose one option. State it as a positive assertion: "We will use X" not "We have decided not to use Y." If you genuinely cannot decide, that is a signal that you need more information — identify what information is missing and who can provide it before proceeding.

### 6. Write the ADR

Use the template in @brian-skills/docs/diagrams. Fill in participants and dissent sections honestly.

---

## ADR catalogue conventions

### Numbering

ADRs are numbered sequentially per repo: `0001`, `0002`, etc. In a monorepo, each service has its own ADR sequence under `services/[service]/docs/adr/`. Cross-cutting ADRs live at the monorepo root under `docs/adr/`.

```
monorepo root:
  docs/adr/
    0001-monorepo-structure.md           ← affects all services
    0002-krakenD-as-api-gateway.md
    0003-rabbitmq-for-async-events.md

services/auth-service/docs/adr/
    0001-use-hexagonal-architecture.md   ← specific to this service
    0002-prisma-over-typeorm.md
```

### Status lifecycle

```
Proposed → Accepted → (optionally) Superseded by ADR-XXXX
```

- `Proposed` — written, pending review or confirmation
- `Accepted` — the decision is in effect
- `Superseded` — a newer ADR replaces this one; never delete, always link

### Superseding an ADR

When a decision changes, do not edit the old ADR. Create a new one:

```markdown
# ADR-0007: Switch from Prisma to Drizzle

**Status:** Accepted

## Context

ADR-0002 established Prisma as the ORM. Since then, [reason for change].
This ADR supersedes ADR-0002.
```

And update the old one:

```markdown
**Status:** Superseded by ADR-0007
```

---

## ADR in the solutions architect workflow

When the solutions-architect skill produces a design, it always ends with an ADR. The ADR captures:

- Why sync was chosen over async (or vice versa) for each interaction
- Why a specific exchange topology was chosen
- What alternatives were considered and rejected
- Who participated in the design session

The sequence is: design first, ADR second. Never write the ADR before the design is settled — the ADR documents a decision, not a proposal in progress.

---

## Facilitating a decision with the agent

If you are undecided and want the agent to help you reason through it, provide:

```
Decision needed: [one sentence problem statement]
Constraints: [list]
Options I am considering: [list]
What I already know: [any relevant context]
```

The agent will apply the decision-making process above, evaluate each option against your constraints, and recommend one with rationale. You confirm or override. Then the ADR is written.
