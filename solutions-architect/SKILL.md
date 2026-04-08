---
name: solutions-architect
description: Use this skill when designing a new feature, flow, or system that spans multiple services.
---

# Skill: Solutions Architect

Use this skill when designing a new feature, flow, or system that spans multiple services. The output is an architectural design: communication decisions, service responsibilities, diagrams, and an ADR. No code is generated here — that belongs to the bootstrap and hexagonal skills.

---

## Process overview

```
1. UNDERSTAND  → clarify the requirement and its constraints
2. DECOMPOSE   → identify services involved and their responsibilities
3. DECIDE      → choose sync vs async for each interaction, with rationale
4. DESIGN      → produce the full flow: C4 diagrams + sequence diagram
5. DOCUMENT    → write the ADR capturing the decision and its context
```

Do not skip phases. A diagram without a decision rationale is decoration.

---

## Phase 1 — Understand

Before drawing anything, answer these questions. Ask the user if any are unclear:

**Functional:**

- What is the trigger? (user action, scheduled job, external webhook, internal event)
- What is the observable outcome? (what does the user or system see when it's done)
- What are the failure modes? (what happens if a service is down, slow, or returns an error)
- Is the operation idempotent? (can it be retried safely)

**Non-functional:**

- Latency requirement: does the caller need a synchronous response, or can it fire and forget?
- Consistency requirement: does data need to be immediately consistent, or is eventual consistency acceptable?
- Volume: approximate events/requests per second at peak
- Ordering: do events need to be processed in order?

**Constraints:**

- Which services already exist? Which need to be created?
- Are there existing contracts (APIs, event schemas) that cannot change?
- Are there regulatory or data residency constraints?

---

## Phase 2 — Decompose

Identify every service involved in the flow. For each one, state:

| Service | Role in this flow                              | Owns what data | Calls / is called by |
| ------- | ---------------------------------------------- | -------------- | -------------------- |
| [name]  | [producer / consumer / orchestrator / gateway] | [entities]     | [other services]     |

Rules:

- Each service owns its data — no service reads another service's database directly
- A service that orchestrates a flow is an orchestrator, not a gateway
- KrakenD is always the entry point for external HTTP traffic — never bypass it
- If a service needs data owned by another, it either calls its API (sync) or subscribes to its events (async)

---

## Phase 3 — Decide: sync vs async

For each interaction between services, decide explicitly. Use this decision framework:

### Choose synchronous (HTTP) when:

- The caller needs the result to continue (e.g. auth check, data retrieval, price calculation)
- The operation must be atomic from the caller's perspective
- Latency SLA is tight (< 500ms end-to-end)
- The failure of the downstream service should immediately fail the caller's request
- The operation is a query (read-only, no side effects)

### Choose asynchronous (RabbitMQ) when:

- The caller does not need the result immediately (fire and forget)
- The operation is a side effect: sending email, updating a read model, triggering a downstream process
- The downstream service can be temporarily unavailable without failing the primary flow
- Multiple services need to react to the same event (fan-out)
- You need to decouple the pace of producer and consumer (backpressure)
- The operation is a command that may need to be retried

### Hybrid — synchronous command, asynchronous side effects:

The most common pattern. The primary operation is synchronous (user gets immediate feedback), side effects are published as events and processed asynchronously.

```
User → KrakenD → Service A (sync, returns result)
                      ↓ publishes event
              Service B (async consumer)
              Service C (async consumer)
```

### Never use async when:

- The result is needed in the same request/response cycle
- The operation requires distributed transactions (use sagas carefully instead)
- Ordering is critical and cannot be guaranteed by the broker configuration

---

## Phase 4 — Design

Produce three diagrams in sequence. Each builds on the previous.

### Diagram 1: C4 Level 2 update (Mermaid)

If the flow introduces a new service or a new connection between existing services, update the Container diagram. Show only the services involved in this flow plus their immediate neighbours.

```mermaid
graph LR
  U([User]) --> GW[KrakenD\nAPI Gateway]
  GW --> SVC_A[Service A\nNode.js]
  SVC_A --> DB_A[(PostgreSQL)]
  SVC_A --> Q[RabbitMQ]
  Q --> SVC_B[Service B\nNode.js]
  Q --> SVC_C[Service C\nNode.js]
```

### Diagram 2: Sequence diagram (PlantUML)

Show the full flow including:

- Happy path
- At least one failure/compensation path
- Async message delivery (use `-->` with a note indicating async)
- KrakenD as the entry point for all external calls

```plantuml
@startuml
skinparam monochrome true
skinparam shadowing false
skinparam defaultFontName monospaced

actor User
participant "KrakenD" as GW
participant "Service A" as A
participant "RabbitMQ" as Q
participant "Service B" as B
participant "Service C" as C

User -> GW: POST /orders
GW -> A: POST /orders (forwarded)
A -> A: validate + create order
A -> DB: save order
A --> GW: 201 { orderId }
GW --> User: 201 { orderId }

note over A, Q: async — fire and forget
A -> Q: publish OrderCreated
Q --> B: deliver OrderCreated
B -> B: update inventory
Q --> C: deliver OrderCreated
C -> C: send confirmation email

== Failure path ==
A -> DB: save order
DB --> A: error (constraint violation)
A --> GW: 409 Conflict
GW --> User: 409 { error }
@enduml
```

### Diagram 3: Event/message design (if async flows exist)

For every RabbitMQ message in the flow, define:

```
Exchange:  [name] (type: direct | topic | fanout | headers)
Queue:     [name]
Routing key: [key]

Message payload:
{
  eventType: "[ServiceName].[EntityName].[PastTenseVerb]"  e.g. "Order.Order.Created"
  eventId: uuid
  occurredAt: ISO8601
  payload: { ... }
}
```

**Event naming convention:** `[BoundedContext].[Entity].[PastTenseVerb]`

- `Order.Order.Created`
- `Auth.User.Registered`
- `Inventory.Stock.Reserved`

**Exchange strategy:**

- `direct` — one producer, one consumer, known routing key
- `topic` — one producer, multiple consumers with pattern-matched routing keys
- `fanout` — broadcast to all queues bound to the exchange, no routing key

**Always include:**

- Dead letter exchange (DLX) for failed messages
- Message TTL for time-sensitive events
- Consumer acknowledgement mode (manual ack — never auto-ack in production)

---

## Phase 5 — Document (ADR)

Write an ADR following the template in `@brian-skills/docs/diagrams`. Sections specific to architectural decisions:

**Context** must include:

- The trigger and the observable outcome
- The consistency and latency requirements identified in Phase 1
- Any existing constraints

**Decision** must state:

- Which interactions are sync and which are async, and why
- Exchange type and topology for async flows
- Which services are new vs existing

**Consequences** must address:

- What happens if RabbitMQ is down (async flows)
- What happens if a downstream service is down (sync flows)
- Operational complexity added (new queues, new consumers to monitor)

---

## Stack reference

### KrakenD — API Gateway

- Entry point for all external HTTP traffic
- Handles auth validation (Keycloak JWT), rate limiting, routing
- Never bypassed — external clients never call services directly
- Does NOT orchestrate business logic — pure routing and cross-cutting concerns

### RabbitMQ — Message Broker

- Default exchange type: `topic` for domain events, `direct` for commands
- All consumers use manual acknowledgement
- Every queue has a dead letter exchange configured
- Message payload always includes `eventType`, `eventId`, `occurredAt`

### Service-to-service sync

- Direct HTTP between services (no gateway for internal traffic)
- Use circuit breaker pattern for critical dependencies
- Timeout on every outbound call — never wait indefinitely

---

## Anti-patterns to flag and reject

| Anti-pattern                                               | Why                                             | Alternative                                 |
| ---------------------------------------------------------- | ----------------------------------------------- | ------------------------------------------- |
| Service reads another service's DB directly                | Breaks service autonomy                         | Expose API or publish events                |
| Synchronous chain of 3+ services                           | Cascading failures, high latency                | Break with async + eventual consistency     |
| External client calls service directly (bypassing KrakenD) | No auth, no rate limiting, no observability     | Route through KrakenD                       |
| Auto-ack on RabbitMQ consumers                             | Message lost if consumer crashes mid-processing | Manual ack after successful processing      |
| No dead letter exchange                                    | Failed messages silently dropped                | Always configure DLX                        |
| Generic event names (`UserEvent`, `DataChanged`)           | Impossible to route or filter correctly         | `[BoundedContext].[Entity].[Verb]`          |
| Distributed transaction across services                    | Tight coupling, two-phase commit complexity     | Saga pattern with compensating transactions |
| Shared database between services                           | Schema coupling, deployment coupling            | Each service owns its data                  |

---

## Output checklist

Before delivering the design, verify:

- [ ] Every interaction has an explicit sync/async decision with rationale
- [ ] No service reads another service's database
- [ ] KrakenD is the entry point for all external traffic
- [ ] Sequence diagram includes at least one failure path
- [ ] Every async message has exchange, queue, routing key, and payload schema defined
- [ ] Every async flow has a dead letter exchange
- [ ] ADR written with participants table filled
- [ ] C4 Level 2 updated if new services or connections were added
