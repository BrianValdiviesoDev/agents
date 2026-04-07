# Skill: Documentation & Diagrams

Use this skill whenever you need to create or update technical documentation or diagrams for any project. Defines which tool to use for each type of documentation, the exact format conventions, and where each artefact lives.

---

## Documentation types and their tools

| Type                        | Tool               | Format       | Where                  |
| --------------------------- | ------------------ | ------------ | ---------------------- |
| C4 Level 1 — System Context | Mermaid            | `.md` embed  | `docs/architecture.md` |
| C4 Level 2 — Container      | Mermaid            | `.md` embed  | `docs/architecture.md` |
| C4 Level 3 — Component      | PlantUML           | `.puml` file | `docs/diagrams/`       |
| C4 Level 4 — Code / Class   | PlantUML           | `.puml` file | `docs/diagrams/`       |
| Sequence / flow diagrams    | PlantUML           | `.puml` file | `docs/diagrams/`       |
| Architecture decisions      | ADR (markdown)     | `.md` file   | `docs/adr/`            |
| API contracts               | OpenAPI / AsyncAPI | `.yaml` file | `docs/specs/`          |
| README                      | Markdown           | `README.md`  | repo root              |

---

## C4 model — methodology

C4 is the primary methodology for documenting architecture. Every project must have at least Level 1 and Level 2. Levels 3 and 4 are generated on demand per service or component.

The four levels zoom progressively inward:

| Level | Name           | Question it answers                                        | Audience               |
| ----- | -------------- | ---------------------------------------------------------- | ---------------------- |
| 1     | System Context | What does the system do and who uses it?                   | Everyone               |
| 2     | Container      | What are the deployable units and how do they communicate? | Developers, architects |
| 3     | Component      | What are the major components inside a container?          | Developers             |
| 4     | Code / Class   | How is a component implemented internally?                 | Developers             |

**Rule:** Never skip a level. A Level 3 diagram without a Level 2 parent has no context.

---

## Mermaid — C4 Levels 1 and 2

Use Mermaid for Levels 1 and 2. They need to render inline in GitHub or Notion without extra tooling.

### Format rules

- Always use named nodes, never anonymous shapes
- Direction: `LR` (left-right) for context and container diagrams
- Label format: `Name\n[Technology or role]`
- External systems: use `([...])` cylinder or `>...]` asymmetric shape to visually distinguish
- Keep labels short — max 5 words per node

### C4 Level 1 — System Context

Shows the system as a black box, its users, and the external systems it interacts with.

```mermaid
graph LR
  U([User]) --> SYS[Xpinal\n\nWeb application]
  SYS --> AUTH([Keycloak\n\nIdentity provider])
  SYS --> PAY([Stripe\n\nPayment gateway])
  SYS --> MAIL([SendGrid\n\nEmail service])
```

### C4 Level 2 — Container

Zooms into the system boundary. Shows the deployable units (frontend, backend services, databases, queues) and their communication paths.

```mermaid
graph LR
  U([User]) --> FE[Frontend\nReact / Next.js]
  FE --> GW[API Gateway\nKrakenD]
  GW --> SVC_A[Service A\nNode.js]
  GW --> SVC_B[Service B\nNode.js]
  SVC_A --> DB_A[(PostgreSQL\nService A DB)]
  SVC_A --> Q[RabbitMQ\nMessage queue]
  SVC_B --> Q
  SVC_B --> DB_B[(PostgreSQL\nService B DB)]
  GW --> AUTH([Keycloak\nIdentity provider])
```

### When NOT to use Mermaid

- Levels 3 and 4 — use PlantUML
- Sequence diagrams with more than 4 actors — use PlantUML
- Anything that needs fine-grained layout control

---

## PlantUML — C4 Levels 3 and 4, sequences, and flows

Use PlantUML for Levels 3 and 4, sequence diagrams, and any diagram that needs precise layout.

### Global style rule — always include at the top of every `.puml` file

```plantuml
@startuml
skinparam monochrome true
skinparam shadowing false
skinparam defaultFontName monospaced
```

`skinparam monochrome true` is non-negotiable. No colors, no gradients.

### When to use

- Sequence diagrams (request/response flows, use case walkthroughs)
- Component diagrams (service internals, module dependencies)
- Class diagrams (domain model detail)
- State machines

### File naming

```
docs/diagrams/
  c4-l3-[service-name].puml     # C4 Level 3 — component
  c4-l4-[component-name].puml   # C4 Level 4 — code/class
  seq-[use-case-name].puml      # sequence diagram
  state-[entity-name].puml      # state machine
```

### C4 Level 3 — Component (PlantUML)

Shows the internal components of a single container and their relationships.

```plantuml
@startuml
skinparam monochrome true
skinparam shadowing false
skinparam defaultFontName monospaced

title User Service — Component Diagram (C4 Level 3)

package "User Service [Node.js]" {
  component "HTTP Handler\n[Express]" as H
  component "RegisterUser\n[Use case]" as UC
  component "UserRepository\n[Interface]" as REPO_I
  component "PostgresUserRepository\n[TypeORM]" as REPO
  component "EmailSender\n[Interface]" as EMAIL_I
  component "SendgridEmailSender" as EMAIL
}

database "PostgreSQL" as DB
component "SendGrid\n[External]" as SENDGRID

H --> UC
UC --> REPO_I
UC --> EMAIL_I
REPO ..|> REPO_I
REPO --> DB
EMAIL ..|> EMAIL_I
EMAIL --> SENDGRID
@enduml
```

### Sequence diagram example

```plantuml
@startuml
skinparam monochrome true
skinparam shadowing false
skinparam defaultFontName monospaced

actor User
participant "RegisterUserHandler" as H
participant "RegisterUser\n(use case)" as UC
participant "UserRepository" as R
participant "EmailSender" as E

User -> H: POST /users { email, name }
H -> H: validate DTO
H -> UC: execute(dto)
UC -> R: findByEmail(email)
R --> UC: null
UC -> UC: User.create(...)
UC -> R: save(user)
UC -> E: send(welcome email)
UC --> H: UserResponseDto
H --> User: 201 { id, email, name }
@enduml
```

### Component diagram example

```plantuml
@startuml
skinparam monochrome true
skinparam shadowing false
skinparam defaultFontName monospaced

package "framework" {
  [HTTP Handler]
  [DI Container]
}

package "application" {
  [RegisterUser]
}

package "domain" {
  [User]
  [UserRepository <<interface>>]
}

package "infrastructure" {
  [PostgresUserRepository]
}

[HTTP Handler] --> [RegisterUser]
[RegisterUser] --> [UserRepository <<interface>>]
[PostgresUserRepository] ..|> [UserRepository <<interface>>]
[DI Container] --> [PostgresUserRepository]
@enduml
```

---

## ADRs — Architecture Decision Records

Use ADRs to document any decision that is hard to reverse or has significant architectural impact.

### When to write an ADR

- Choosing a framework or library
- Defining a cross-cutting pattern (error handling, auth strategy, event format)
- Departing from a default convention in this skill set
- Any decision the team debated before settling

### File naming

```
docs/adr/
  0001-use-hexagonal-architecture.md
  0002-postgresql-as-primary-store.md
  0003-rabbitmq-for-async-events.md
```

Zero-padded 4-digit sequence. Never reuse or delete numbers — supersede instead.

### ADR template

```markdown
# ADR-NNNN: [Short title]

**Date:** YYYY-MM-DD
**Status:** Proposed | Accepted | Superseded by ADR-XXXX

## Context

What is the situation that requires a decision? What constraints exist?

## Decision

What have we decided to do?

## Consequences

What are the positive outcomes? What are the trade-offs or risks?

## Alternatives considered

What other options were evaluated and why were they rejected?

## Participants

| Name   | Role   | Position                      |
| ------ | ------ | ----------------------------- |
| [Name] | [Role] | Agrees / Disagrees / Abstains |

## Opinions and dissent

_Space for any participant who wants to record a different view, a concern, or a
minority opinion. Agreement does not need to be recorded here — only departures
from the decision or nuances worth preserving._

**[Name] ([Role]):**
[Their opinion, concern, or dissenting argument. Be specific — generic disagreement
is not useful. Explain what you would have decided and why.]

---

_If everyone fully agrees, write: "No dissenting opinions recorded."_
```

### Rules

- Status must be one of: `Proposed`, `Accepted`, `Superseded by ADR-XXXX`
- Context section must explain the problem, not the solution
- Never edit an accepted ADR — create a new one that supersedes it
- Every participant must be listed in the Participants table, even if they have no dissent
- Dissent is not a veto — the decision stands, but the disagreement is on the record
- A dissenting opinion must include what the person would have decided, not just that they disagree
- Solo decisions (single author): list yourself as sole participant, leave dissent section empty

---

## README structure

Every repo must have a `README.md` at root with this structure, in this order:

```markdown
# [Project name]

One sentence description.

## Overview

2-3 sentences on what this is and why it exists.

## Architecture

Mermaid diagram of the high-level structure.

## Getting started

Prerequisites, installation, and first run — as commands, not prose.

## Development

How to run tests, linting, and local services.

## Project structure

Brief description of the main directories.

## ADRs

Link to docs/adr/ with a one-line summary of key decisions.
```

---

## When generating documentation with this skill

1. **New project:** crear `README.md` + C4 Level 1 y Level 2 en `docs/architecture.md` + ADR-0001 para la decisión de arquitectura
2. **New service:** crear C4 Level 3 en `docs/diagrams/c4-l3-[service].puml`
3. **New use case:** añadir diagrama de secuencia en `docs/diagrams/seq-[use-case].puml`
4. **New architectural decision:** escribir ADR siempre, aunque parezca obvio. Rellenar la tabla de participantes aunque seas el único
5. **Level order:** nunca generar un Level 3 sin que exista su Level 2 padre
6. Nunca embeber PlantUML en markdown — mantener ficheros `.puml` separados para que CI los pueda renderizar
7. Mermaid va inline en ficheros `.md` — renderiza nativamente en GitHub y Notion
