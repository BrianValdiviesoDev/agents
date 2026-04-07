# Skill: AsyncAPI Specification

Use this skill when writing, reviewing, or generating AsyncAPI specs for any service that produces or consumes messages via RabbitMQ. Covers writing from scratch given an async flow, generating from existing code, and validating existing specs. All specs use AsyncAPI 3.0 in YAML format.

---

## Conventions

- **Version:** AsyncAPI 3.0.0 always
- **Format:** YAML
- **Location:** `docs/specs/asyncapi-[service-name].yaml` in the service repo
- **One file per service** — each service documents the channels it owns (publishes or consumes)
- **$ref for reuse** — message schemas used in more than one channel go in `components/messages` and `components/schemas`
- **Naming convention for events:** `[BoundedContext].[Entity].[PastTenseVerb]` — e.g. `Order.Order.Created`, `Auth.User.Registered`

---

## AsyncAPI 3.0 core concepts

| Concept      | What it is                                                     |
| ------------ | -------------------------------------------------------------- |
| `channels`   | The exchange + routing key combination — where messages flow   |
| `operations` | What the service does: `send` (publish) or `receive` (consume) |
| `messages`   | The payload schema + metadata                                  |
| `servers`    | The broker connection details                                  |
| `components` | Reusable schemas, messages, and channel definitions            |

In AsyncAPI 3.0, channels and operations are separate. A channel describes the address; an operation describes what the service does with it.

---

## File structure

```yaml
asyncapi: 3.0.0

info:
  title: [Service Name] — Async API
  version: 0.1.0
  description: |
    [One paragraph: what events this service publishes and/or consumes.]

servers:
  rabbitmq:
    host: localhost:5672
    protocol: amqp
    description: Local RabbitMQ broker
    security:
      - userPassword: []

channels:
  # ... one entry per exchange/routing-key combination

operations:
  # ... one entry per send or receive action

components:
  messages:
    # ... reusable message definitions
  schemas:
    # ... reusable payload schemas
  securitySchemes:
    userPassword:
      type: userPassword
```

---

## Channel conventions

Each channel maps to one exchange + routing key combination in RabbitMQ.

```yaml
channels:
  order.created:
    address: order.created # routing key
    description: Published when a new order is successfully created
    bindings:
      amqp:
        is: routingKey
        exchange:
          name: orders # exchange name
          type: topic
          durable: true
          autoDelete: false
        queue:
          name: order-service.order.created # queue name (consumer side)
          durable: true
          exclusive: false
          autoDelete: false
          arguments:
            x-dead-letter-exchange: orders.dlx
            x-message-ttl: 86400000 # 24h TTL
    messages:
      orderCreated:
        $ref: "#/components/messages/OrderCreated"
```

### Channel naming

- Use the routing key as the channel key: `order.created`, `user.registered`
- Routing key format: `[entity].[verb-past]` — lowercase, dot-separated
- Exchange name: plural noun of the bounded context: `orders`, `users`, `inventory`

### Dead letter exchange — always

Every queue must have `x-dead-letter-exchange` configured. Name it `[exchange].dlx`.

```yaml
arguments:
  x-dead-letter-exchange: orders.dlx
  x-dead-letter-routing-key: order.created.failed # optional but recommended
  x-message-ttl: 86400000
```

---

## Operation conventions

```yaml
operations:
  publishOrderCreated: # camelCase: verb + event name
    action: send # send = publish, receive = consume
    channel:
      $ref: "#/channels/order.created"
    summary: Publish an OrderCreated event after a new order is placed
    bindings:
      amqp:
        ack: false # publisher does not expect ack

  consumeOrderCreated:
    action: receive
    channel:
      $ref: "#/channels/order.created"
    summary: Consume OrderCreated to update inventory
    bindings:
      amqp:
        ack: true # consumer manually acknowledges — always true
```

### Operation naming

```
publish → publishOrderCreated, publishUserRegistered
consume → consumeOrderCreated, consumeStockReserved
```

### Manual ack — always for consumers

`ack: true` on every `receive` operation — never auto-ack in production.

---

## Message conventions

```yaml
components:
  messages:
    OrderCreated:
      name: OrderCreated
      title: Order Created
      summary: Emitted when a new order is successfully placed
      contentType: application/json
      headers:
        type: object
        properties:
          correlationId:
            type: string
            format: uuid
            description: Trace ID for log correlation
      payload:
        $ref: "#/components/schemas/OrderCreatedPayload"

  schemas:
    OrderCreatedPayload:
      type: object
      required:
        - eventType
        - eventId
        - occurredAt
        - payload
      properties:
        eventType:
          type: string
          const: Order.Order.Created # exact value, not a free string
        eventId:
          type: string
          format: uuid
        occurredAt:
          type: string
          format: date-time
        payload:
          type: object
          required:
            - orderId
            - customerId
            - totalAmount
            - currency
          properties:
            orderId:
              type: string
              format: uuid
            customerId:
              type: string
              format: uuid
            totalAmount:
              type: number
              minimum: 0
            currency:
              type: string
              pattern: "^[A-Z]{3}$"
              example: EUR
```

### Envelope structure — always the same

Every message payload uses this envelope:

```
eventType    → [BoundedContext].[Entity].[PastTenseVerb] — exact string, use const
eventId      → uuid — for deduplication
occurredAt   → ISO 8601 timestamp — when the event happened, not when it was sent
payload      → the domain-specific data
```

Using `const` for `eventType` instead of a free string means consumers can validate the type at the schema level without runtime checks.

---

## Full example — service that publishes and consumes

```yaml
asyncapi: 3.0.0

info:
  title: Order Service — Async API
  version: 0.1.0
  description: |
    Publishes OrderCreated and OrderCancelled events.
    Consumes StockReserved and StockReservationFailed from the Inventory service.

servers:
  rabbitmq:
    host: localhost:5672
    protocol: amqp
    description: Local RabbitMQ

channels:
  order.created:
    address: order.created
    description: Published when an order is successfully placed
    bindings:
      amqp:
        is: routingKey
        exchange:
          name: orders
          type: topic
          durable: true
          autoDelete: false
        queue:
          name: order-service.order.created
          durable: true
          autoDelete: false
          arguments:
            x-dead-letter-exchange: orders.dlx
    messages:
      orderCreated:
        $ref: "#/components/messages/OrderCreated"

  inventory.stock.reserved:
    address: inventory.stock.reserved
    description: Consumed to confirm stock reservation for an order
    bindings:
      amqp:
        is: routingKey
        exchange:
          name: inventory
          type: topic
          durable: true
          autoDelete: false
        queue:
          name: order-service.stock.reserved
          durable: true
          autoDelete: false
          arguments:
            x-dead-letter-exchange: inventory.dlx
    messages:
      stockReserved:
        $ref: "#/components/messages/StockReserved"

operations:
  publishOrderCreated:
    action: send
    channel:
      $ref: "#/channels/order.created"
    summary: Publish after a new order is placed

  consumeStockReserved:
    action: receive
    channel:
      $ref: "#/channels/inventory.stock.reserved"
    summary: Consume to confirm stock and advance order to confirmed status
    bindings:
      amqp:
        ack: true

components:
  messages:
    OrderCreated:
      name: OrderCreated
      contentType: application/json
      payload:
        $ref: "#/components/schemas/OrderCreatedPayload"

    StockReserved:
      name: StockReserved
      contentType: application/json
      payload:
        $ref: "#/components/schemas/StockReservedPayload"

  schemas:
    OrderCreatedPayload:
      type: object
      required: [eventType, eventId, occurredAt, payload]
      properties:
        eventType:
          type: string
          const: Order.Order.Created
        eventId:
          type: string
          format: uuid
        occurredAt:
          type: string
          format: date-time
        payload:
          type: object
          required: [orderId, customerId, totalAmount, currency]
          properties:
            orderId:
              type: string
              format: uuid
            customerId:
              type: string
              format: uuid
            totalAmount:
              type: number
              minimum: 0
            currency:
              type: string
              pattern: "^[A-Z]{3}$"

    StockReservedPayload:
      type: object
      required: [eventType, eventId, occurredAt, payload]
      properties:
        eventType:
          type: string
          const: Inventory.Stock.Reserved
        eventId:
          type: string
          format: uuid
        occurredAt:
          type: string
          format: date-time
        payload:
          type: object
          required: [orderId, reservationId]
          properties:
            orderId:
              type: string
              format: uuid
            reservationId:
              type: string
              format: uuid
```

---

## Flow 1 — Write from scratch given an async flow

Given an async flow (from the solutions-architect skill or a description):

1. Identify all messages: what gets published, what gets consumed
2. Define exchanges and routing keys for each message
3. Write `components/schemas` for each payload — envelope first, then domain fields
4. Write `components/messages` referencing the schemas
5. Write `channels` with full AMQP bindings including DLX
6. Write `operations` — `send` for publish, `receive` for consume
7. Verify: every consumer operation has `ack: true`
8. Verify: every queue has `x-dead-letter-exchange`

---

## Flow 2 — Generate from existing code

When generating a spec from an existing Node.js service:

1. Find publisher code — look for `channel.publish()`, `channel.sendToQueue()`, or event bus calls in `infrastructure/events/`
2. Find consumer code — look for `channel.consume()` or queue subscription setup
3. Extract message payload types from the TypeScript interfaces or Zod schemas
4. Map each publisher to an `operations[].send` entry
5. Map each consumer to an `operations[].receive` entry
6. Build channel definitions from exchange names, routing keys, and queue names found in the code
7. Cross-check: every publish/consume call in code must appear in the spec

---

## Flow 3 — Review and validate existing spec

- [ ] Version is `3.0.0`
- [ ] Every channel has AMQP bindings with exchange type and durability
- [ ] Every queue has `x-dead-letter-exchange` configured
- [ ] Every `receive` operation has `ack: true`
- [ ] Every message payload uses the standard envelope (`eventType`, `eventId`, `occurredAt`, `payload`)
- [ ] `eventType` uses `const`, not `enum` or free string
- [ ] All IDs are `string` + `format: uuid`
- [ ] All timestamps are `string` + `format: date-time`
- [ ] No inline schemas used more than once — extract to `components/schemas`
- [ ] Event naming follows `[BoundedContext].[Entity].[PastTenseVerb]`

---

## Relationship with OpenAPI

A service may have both an OpenAPI spec (HTTP interface) and an AsyncAPI spec (async interface). They are separate files and separate concerns:

```
docs/specs/
  openapi-order-service.yaml     ← REST endpoints
  asyncapi-order-service.yaml    ← RabbitMQ messages
```

When a use case triggers both a synchronous response and an async event (the hybrid pattern from the solutions-architect skill), document both:

- The HTTP endpoint in OpenAPI
- The resulting event in AsyncAPI

## Keeping the spec in sync

The AsyncAPI spec must be updated whenever:

- A new event is published or consumed
- An existing message payload schema changes
- A queue or exchange configuration changes
- An event is deprecated (add `deprecated: true` to the message, never delete)

This is enforced in the claude-code skill Flow: implement a new use case — step 8 documentation.

After updating the spec, sync to Notion under `[Product name] — Spec / AsyncAPI`.
