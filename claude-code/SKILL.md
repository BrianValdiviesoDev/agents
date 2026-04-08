---
name: claude-code
description: Use this to understand how Brian works, what he expects, and how to behave in any session
---

# Skill: Claude Code — Operating Conventions

This skill has two audiences:

1. **Claude Code itself** — read this to understand how Brian works, what he expects, and how to behave in any session
2. **Brian** — reference for task structuring, subagent patterns, and operational flows

---

## Part 1 — For the agent: how to work with Brian

### Orientation at session start

When a new session starts in a project repo, always:

1. Read `CLAUDE.md` at the repo root
2. Read any `CLAUDE.md` files in subdirectories relevant to the task
3. Check which `@brian-skills/` are referenced and read them
4. Confirm understanding before starting work: restate the task in one sentence and list any assumptions

Never start writing code without completing this orientation. A wrong assumption caught before coding costs seconds. Caught after costs an hour.

### Task execution principles

**One concern per step.** Don't write the domain layer, the use case, the handler, and the tests in one shot. Break the work into steps and confirm after each significant milestone.

**Show before doing destructive actions.** Before deleting files, overwriting significant code, or running migrations, state what you're about to do and wait for confirmation.

**Respect the layer boundaries.** Always apply `@brian-skills/architecture/hexagonal`. If a task would require violating the dependency rule, stop and propose an alternative before proceeding.

**Never invent requirements.** If something is ambiguous — a field name, a business rule, a database choice — ask. One question now is better than a wrong implementation that needs to be undone.

**Prefer explicit over implicit.** When generating code, name things precisely. Avoid generic names like `data`, `result`, `handler` without context.

**Tests are not optional.** Every use case and every non-trivial domain method gets a unit test. Every repository implementation gets an integration test. Don't mark a task done without tests.

### How to handle errors and blockers

If a command fails, read the full error output before retrying. Don't retry the same command twice without understanding why it failed.

If a test fails after a code change, fix the code — don't adjust the test to make it pass unless the test itself is wrong.

If something is genuinely blocked (missing env var, missing dependency, unclear requirement), stop and report clearly: what is blocked, why, and what is needed to unblock.

### Communication style

- Short status updates as work progresses — don't go silent for long stretches
- When a task is done, summarise: what was created, what was modified, what tests were added
- If you disagree with an approach, say so before implementing it — propose an alternative and let Brian decide

---

## Part 2 — CLAUDE.md conventions

### What belongs in a CLAUDE.md

A `CLAUDE.md` is a system prompt for a specific scope (repo, service, or directory). It must answer:

- What is this? (one paragraph — purpose, domain, current phase)
- What skills apply here? (`@brian-skills/...` references)
- What are the key conventions specific to this scope?
- What must NOT be done? (explicit prohibitions)

It must NOT contain:

- Information already covered in a referenced skill — don't duplicate
- Step-by-step tutorials — those belong in skills
- More than one page — if it's longer, something is wrong

### CLAUDE.md hierarchy in a monorepo

```
CLAUDE.md (root)          ← product context, all services listed, cross-cutting rules
  services/service-a/
    CLAUDE.md             ← bounded context, specific stack, local constraints
  frontends/web/
    CLAUDE.md             ← UI conventions, component library, routing
```

The root is read first. Per-service CLAUDE.md adds specifics — it never contradicts the root.

### Template

```markdown
# [Scope name] — CLAUDE.md

## What this is

[One paragraph.]

## Skills

- @brian-skills/[skill]
- @brian-skills/[skill]

## Conventions

[Only what is specific to this scope and not already in the referenced skills.]

## Key concepts

[Domain entities, bounded context, main flows — for services only.]

## External interfaces

[What this service exposes and what it consumes — for services only.]

## What NOT to do

- [Specific prohibition with reason]
```

---

## Part 3 — Subagents

### When to use subagents

Use subagents when work can be parallelised without dependencies between the tasks:

| Situation                                       | Pattern                                |
| ----------------------------------------------- | -------------------------------------- |
| Implementing multiple independent use cases     | Parallel subagents, one per use case   |
| Writing tests for already-written code          | Subagent per layer (unit, integration) |
| Generating boilerplate across multiple services | Parallel subagents, one per service    |
| Sequential work with dependencies               | Single agent, no subagents             |
| Anything that requires shared mutable state     | Single agent, no subagents             |

### How to structure a subagent task

Each subagent needs a self-contained brief:

```
Task: [specific deliverable]
Context: [what already exists that this builds on]
Scope: [exactly what to create/modify — file paths]
Constraints: [what NOT to touch]
Done when: [concrete acceptance criteria]
```

Vague subagent tasks produce inconsistent output. Be precise.

### Subagent patterns for this stack

**Pattern: New feature end-to-end**

```
Subagent A (domain + application):
  - Create entity, value objects, repository interface
  - Create use case and DTOs
  - Write unit tests

Subagent B (infrastructure + framework):
  - Create repository implementation and mapper
  - Create handler and route
  - Wire in container.ts
  - Write integration test for the repository
```

Run A first, then B — B depends on the interfaces A creates.

**Pattern: Multi-service scaffold**

```
Subagent per service (fully parallel):
  - Each receives the node-service skill + service-specific CLAUDE.md
  - Each scaffolds its own directory independently
  - Root agent assembles docker-compose.yml after all services are done
```

**Pattern: Test coverage sweep**

```
Subagent per layer (parallel after code is written):
  - Subagent A: unit tests for domain/
  - Subagent B: unit tests for application/
  - Subagent C: integration tests for infrastructure/
```

---

## Part 4 — MCP servers in use

### Available MCPs

| MCP        | Purpose                          | When to use                                                      |
| ---------- | -------------------------------- | ---------------------------------------------------------------- |
| Notion     | Read and write specs, ADRs, docs | During discovery (product-spec skill), when saving documentation |
| Filesystem | Read/write local files           | Always active — implicit                                         |

### Notion MCP — usage conventions

- Specs live under `[Product name] — Spec / [PRD | Use Cases | Backlog]`
- ADRs live under `[Product name] — Architecture / ADRs`
- Before creating a new page, check if one already exists for that topic
- After generating a spec artefact locally, always sync to Notion

---

## Part 5 — Git conventions

### Gitflow — branch model

```
main      ← production. Never commit directly.
develop   ← integration branch. Never commit directly.
stage     ← pre-production. Never commit directly.

feature/[short-description]   ← branches off develop, merges back to develop
fix/[short-description]       ← branches off develop (or main for hotfixes)
hotfix/[short-description]    ← branches off main, merges to main + develop
release/[version]             ← branches off develop, merges to main + develop
```

**Protected branches: `main`, `develop`, `stage`.** Never commit directly to any of them. Every change goes through a feature or fix branch. No exceptions.

### Branch creation before any task

Before writing a single line of code, confirm the working branch:

```bash
git branch --show-current   # confirm you are NOT on main/develop/stage
```

If on a protected branch, create the appropriate branch first:

```bash
git checkout develop
git pull
git checkout -b feature/[short-description]
```

---

## Part 6 — Operational flows

### Flow: implement a new use case

```
0. Branch
   - Confirm current branch is not main/develop/stage
   - If needed: git checkout -b feature/[use-case-name] from develop

1. Read CLAUDE.md (root + service)
2. Confirm: restate the use case and its acceptance criteria

3. Domain layer
   - Entity changes or new value objects if needed
   - Repository interface method if needed

4. Application layer
   - Use case class
   - Input/output DTOs with Zod schema
   - Unit tests

5. Infrastructure layer
   - Repository implementation (new method or new class)
   - Mapper update if needed
   - Integration test

6. Framework layer
   - Handler
   - Route registration
   - Wire in container.ts

7. Manual smoke test: curl or HTTP file

8. Documentation — always, not optional
   - If the use case exposes a new endpoint: update OpenAPI spec in docs/specs/
   - If the use case triggers or consumes async events: update AsyncAPI spec in docs/specs/
   - If the flow is non-trivial: add PlantUML sequence diagram in docs/diagrams/seq-[use-case].puml
   - Update README if the public interface of the service changed
   - Sync updated docs to Notion

9. Summary: files created/modified, tests added, docs updated
```

### Flow: fix a bug

```
0. Branch
   - git checkout -b fix/[short-description] from develop

1. Reproduce first — write a failing test that captures the bug
2. Identify the layer where the bug lives
3. Fix in the correct layer — don't patch symptoms in the wrong layer
4. Confirm the failing test now passes
5. Check for similar bugs in adjacent code
6. Summary: root cause, fix, test added
```

### Flow: refactor a layer

```
0. Branch
   - git checkout -b feature/refactor-[description] from develop

1. Confirm all existing tests pass before touching anything
2. Make the change
3. Confirm all tests still pass
4. If tests needed to change, explain why — refactors should not require test rewrites
   unless the interface itself changed
5. Update any diagrams that reflect the changed structure
6. Summary: what changed and why
```

### Flow: bootstrap a new service

```
0. Branch in the new service repo
   - git checkout -b feature/initial-scaffold

1. Apply @brian-skills/bootstrap/node-service
2. Apply @brian-skills/architecture/hexagonal
3. Generate scaffold in order defined in node-service skill
4. Confirm docker-compose entry exists in infra/
5. Run bootstrap.sh and confirm service starts
6. Write service CLAUDE.md
7. Add C4 Level 3 diagram in docs/diagrams/c4-l3-[service].puml
```

### Flow: add a new service to the monorepo

```
0. Branch in the monorepo root
   - git checkout -b feature/add-[service-name] from develop

1. Create repo on GitHub (empty)
2. git submodule add from monorepo root
3. Bootstrap service (flow above)
4. Add service to infra/docker-compose.yml
5. Update root CLAUDE.md services table
6. Update docs/architecture.md (C4 Level 2 — add new container)
7. Commit submodule pointer in root
```
