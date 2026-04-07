# Skill: Product Spec

Use this skill when the user wants to define a new product or feature from scratch. The process is conversational — the agent guides the user through a structured discovery interview before generating any artefact. Never generate output before completing the interview.

---

## Process overview

```
1. DISCOVER   → interview the user to extract the necessary information
2. VALIDATE   → summarise understanding and get explicit confirmation
3. GENERATE   → produce PRD, use cases, and user story backlog
4. PERSIST    → save to Notion (source of truth) + repo snapshot
```

Do not skip or compress phases. A rushed spec produces a wrong product.

---

## Phase 1 — Discovery interview

Conduct a structured interview. Ask questions **one topic at a time** — never dump all questions at once. Wait for the answer before continuing. If an answer is vague, ask one follow-up before moving on.

Cover these topics in this order:

### 1. Problem

- What problem does this solve?
- Who has this problem? (be specific — not "users", but which kind of user)
- How are they solving it today, if at all?
- Why is the current solution insufficient?

### 2. Goal

- What does success look like in 3 months?
- What does success look like in 12 months?
- Is there a business metric this needs to move? (revenue, retention, activation...)

### 3. Users and actors

- Who are the different types of users or roles?
- For each role: what is their primary motivation? what is their main frustration?
- Are there non-human actors? (external systems, scheduled jobs, webhooks...)

### 4. Core functionality

- If you could only ship three things, what would they be?
- Walk me through the most important user journey step by step
- What explicitly is OUT of scope for the first version?

### 5. Constraints

- Are there technical constraints? (existing stack, infrastructure, integrations required)
- Are there time constraints? (deadlines, dependencies on other teams or projects)
- Are there regulatory or compliance constraints?

### 6. Open questions

- What do you not know yet that could change the direction?
- What assumptions are you making that haven't been validated?

---

## Phase 2 — Validate

Before generating anything, produce a structured summary of what was learned and ask for explicit confirmation:

```
Here is my understanding before I generate the spec. Please confirm or correct:

**Problem:** [one sentence]
**Target users:** [list of roles with one-line description each]
**Goal (v1):** [what success looks like]
**Core scope:** [3-5 bullet points of what's in]
**Out of scope:** [explicit exclusions]
**Key constraints:** [list]
**Open assumptions:** [list of things assumed but not validated]

Does this match your intent? Any corrections before I proceed?
```

Do not proceed until the user confirms. If they correct something, update the summary and confirm again.

---

## Phase 3 — Generate artefacts

Generate all three artefacts in sequence. Each one builds on the previous.

---

### Artefact 1: PRD (Product Requirements Document)

File: `docs/specs/prd-[product-slug].md`

```markdown
# PRD: [Product name]

**Version:** 1.0
**Date:** YYYY-MM-DD
**Status:** Draft | Review | Approved
**Author:** [name]

---

## Problem statement

[2-3 sentences. What is broken, for whom, and why it matters.]

## Goal

[What this product/feature needs to achieve. Measurable where possible.]

### Success metrics

| Metric   | Baseline  | Target | Timeframe |
| -------- | --------- | ------ | --------- |
| [metric] | [current] | [goal] | [when]    |

## Users and roles

| Role   | Description    | Primary motivation          |
| ------ | -------------- | --------------------------- |
| [Role] | [who they are] | [what they want to achieve] |

## Scope

### In scope (v1)

- [feature or capability]

### Out of scope (v1)

- [explicit exclusion and brief reason]

## Functional requirements

### [Functional area 1]

- FR-01: [requirement]
- FR-02: [requirement]

### [Functional area 2]

- FR-03: [requirement]

## Non-functional requirements

- NFR-01: [performance, security, scalability, compliance...]

## Constraints

[Technical, time, regulatory constraints identified during discovery.]

## Open questions and assumptions

| #   | Question / Assumption | Owner           | Status      |
| --- | --------------------- | --------------- | ----------- |
| 1   | [assumption made]     | [who validates] | Unvalidated |

## Deferred to future versions

[Things deliberately not in v1 — not forgotten, explicitly parked.]
```

---

### Artefact 2: Use cases

File: `docs/specs/use-cases-[product-slug].md`

One use case per primary user journey identified in discovery. Template for each:

```markdown
## UC-NN: [Use case name]

**Actor:** [primary role]
**Goal:** [what the actor wants to achieve]
**Preconditions:** [what must be true before this starts]

### Main flow

1. [step]
2. [step]
3. [step]

### Alternative flows

- **A1 — [condition]:** [what happens instead at step N]

### Exception flows

- **E1 — [error condition]:** [system response]

### Postconditions

[What is true after successful completion.]
```

Rules:

- Main flow is happy path only — no branching
- Alternative flows cover valid variations (e.g. user already exists → login instead)
- Exception flows cover errors and system failures
- Each step is a single action by one actor — no compound steps
- Reference FR codes from the PRD where applicable

---

### Artefact 3: User story backlog

File: `docs/specs/backlog-[product-slug].md`

```markdown
# Backlog: [Product name]

## Epics

| ID   | Epic        | Description    |
| ---- | ----------- | -------------- |
| E-01 | [Epic name] | [one sentence] |

---

## Stories

### E-01 — [Epic name]

#### US-001: [Story title]

**As a** [role]
**I want to** [action]
**So that** [outcome / value]

**Acceptance criteria:**

- [ ] [concrete, testable criterion]
- [ ] [concrete, testable criterion]
- [ ] [concrete, testable criterion]

**Notes:** [edge cases, dependencies, UC reference — optional]
**Size:** XS | S | M | L | XL
**Priority:** Must | Should | Could | Won't
```

Rules:

- Every story needs at least 2 acceptance criteria
- Criteria are testable — avoid "works correctly" or "is easy to use"
- Size is relative effort: XS = trivial, XL = needs splitting
- Priority follows MoSCoW: Must (v1 non-negotiable), Should (v1 if possible), Could (nice to have), Won't (explicitly deferred)
- An XL story must be split before it enters development
- Add `UC-NN` reference in Notes when the story maps to a use case

---

## Phase 4 — Persist

### Notion (source of truth)

Create a parent page `[Product name] — Spec` and three child pages:

```
[Product name] — Spec
  ├── PRD
  ├── Use Cases
  └── Backlog
```

Use Notion MCP to create the pages. Set the PRD status property to `Draft`.

### Repo snapshot

Save the markdown files to `docs/specs/` in the project repo:

```
docs/specs/
  prd-[product-slug].md
  use-cases-[product-slug].md
  backlog-[product-slug].md
```

Commit message: `docs: add initial spec for [product name]`

---

## Quality checks before delivering

- [ ] Every FR in the PRD is covered by at least one use case
- [ ] Every use case is covered by at least one user story
- [ ] Every Must-priority story has at least 3 acceptance criteria
- [ ] No story references an out-of-scope item
- [ ] Open questions from discovery are listed in the PRD assumptions table
- [ ] Product slug is consistent across all three filenames

If any check fails, fix before delivering.
