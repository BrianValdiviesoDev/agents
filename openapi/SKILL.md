# Skill: OpenAPI Specification

Use this skill when writing, reviewing, or generating OpenAPI specs for any service. Covers writing from scratch given a use case, generating from existing code, and validating existing specs. All specs use OpenAPI 3.1 in YAML format.

---

## Conventions

- **Version:** OpenAPI 3.1.0 always — no reason to use 3.0 in new projects
- **Format:** YAML — more readable than JSON for humans and diffs
- **Location:** `docs/specs/openapi-[service-name].yaml` in the service repo
- **One file per service** — do not split across multiple files unless the spec exceeds ~1000 lines
- **$ref for reuse** — schemas used in more than one place go in `components/schemas`
- **Errors are schemas too** — define error response shapes in `components/schemas`

---

## File structure

```yaml
openapi: 3.1.0

info:
  title: [Service Name] API
  version: 0.1.0
  description: |
    [One paragraph: what this service exposes and to whom.]

servers:
  - url: http://localhost:{port}
    description: Local development
    variables:
      port:
        default: '3000'
  - url: https://api.[product].com/[service]
    description: Production (via KrakenD)

tags:
  - name: [resource]
    description: [what operations on this resource do]

paths:
  # ... endpoints grouped by tag

components:
  schemas:
    # ... reusable schemas
  responses:
    # ... reusable responses (errors)
  parameters:
    # ... reusable parameters (pagination, filters)
  securitySchemes:
    bearerAuth:
      type: http
      scheme: bearer
      bearerFormat: JWT
```

---

## Path conventions

### Naming

- Lowercase, hyphen-separated: `/user-profiles`, not `/userProfiles`
- Plural nouns for collections: `/orders`, `/users`
- Singular noun for a specific resource: `/orders/{orderId}`
- Nested resources only one level deep: `/orders/{orderId}/items`, never `/orders/{orderId}/items/{itemId}/notes`
- Actions that don't map to CRUD use a verb suffix: `/orders/{orderId}/cancel`, `/invoices/{invoiceId}/send`

### HTTP methods

| Operation       | Method | Path                     | Success status |
| --------------- | ------ | ------------------------ | -------------- |
| List collection | GET    | `/resources`             | 200            |
| Get one         | GET    | `/resources/{id}`        | 200            |
| Create          | POST   | `/resources`             | 201            |
| Full replace    | PUT    | `/resources/{id}`        | 200            |
| Partial update  | PATCH  | `/resources/{id}`        | 200            |
| Delete          | DELETE | `/resources/{id}`        | 204            |
| Action          | POST   | `/resources/{id}/action` | 200            |

---

## Schema conventions

### Required fields

Always declare `required` explicitly — do not rely on the absence of a field to mean optional.

```yaml
UserResponse:
  type: object
  required:
    - id
    - email
    - name
    - createdAt
  properties:
    id:
      type: string
      format: uuid
    email:
      type: string
      format: email
    name:
      type: string
    createdAt:
      type: string
      format: date-time
```

### Nullable vs optional

In OpenAPI 3.1, use `nullable` via type union:

```yaml
# Optional field (may be absent)
nickname:
  type: string

# Nullable field (present but may be null)
deletedAt:
  type: [string, "null"]
  format: date-time
```

### IDs

Always `string` with `format: uuid` — never `integer` for public-facing IDs.

### Dates and times

- `format: date-time` for timestamps (ISO 8601, UTC): `2024-01-15T10:30:00Z`
- `format: date` for calendar dates: `2024-01-15`

### Enums

```yaml
status:
  type: string
  enum: [pending, active, cancelled, completed]
  description: Current order status
```

### Pagination (list endpoints)

```yaml
PaginatedResponse:
  type: object
  required:
    - data
    - pagination
  properties:
    data:
      type: array
      items:
        $ref: "#/components/schemas/[ItemSchema]"
    pagination:
      type: object
      required:
        - page
        - pageSize
        - total
        - totalPages
      properties:
        page:
          type: integer
          minimum: 1
        pageSize:
          type: integer
          minimum: 1
          maximum: 100
        total:
          type: integer
        totalPages:
          type: integer
```

---

## Error responses

Define all error shapes in `components/schemas` and `components/responses`. Never inline error schemas in individual endpoints.

```yaml
components:
  schemas:
    ErrorResponse:
      type: object
      required:
        - error
        - message
        - requestId
      properties:
        error:
          type: string
          description: Machine-readable error type
          example: UserNotFoundError
        message:
          type: string
          description: Human-readable description
        requestId:
          type: string
          format: uuid
        details:
          type: object
          description: Additional context (validation errors, etc.)

    ValidationErrorResponse:
      allOf:
        - $ref: "#/components/schemas/ErrorResponse"
        - type: object
          properties:
            details:
              type: object
              additionalProperties:
                type: array
                items:
                  type: string
              example:
                email: ["Invalid email format"]
                name: ["Required"]

  responses:
    BadRequest:
      description: Validation error
      content:
        application/json:
          schema:
            $ref: "#/components/schemas/ValidationErrorResponse"
    Unauthorized:
      description: Missing or invalid token
      content:
        application/json:
          schema:
            $ref: "#/components/schemas/ErrorResponse"
    NotFound:
      description: Resource not found
      content:
        application/json:
          schema:
            $ref: "#/components/schemas/ErrorResponse"
    InternalServerError:
      description: Unexpected server error
      content:
        application/json:
          schema:
            $ref: "#/components/schemas/ErrorResponse"
```

---

## Full endpoint example

```yaml
paths:
  /users:
    post:
      tags:
        - users
      summary: Register a new user
      operationId: registerUser
      security:
        - bearerAuth: []
      requestBody:
        required: true
        content:
          application/json:
            schema:
              $ref: "#/components/schemas/RegisterUserRequest"
            example:
              email: brian@example.com
              name: Brian
      responses:
        "201":
          description: User registered successfully
          content:
            application/json:
              schema:
                $ref: "#/components/schemas/UserResponse"
        "400":
          $ref: "#/components/responses/BadRequest"
        "409":
          description: Email already registered
          content:
            application/json:
              schema:
                $ref: "#/components/schemas/ErrorResponse"
        "500":
          $ref: "#/components/responses/InternalServerError"

  /users/{userId}:
    get:
      tags:
        - users
      summary: Get user by ID
      operationId: getUserById
      security:
        - bearerAuth: []
      parameters:
        - name: userId
          in: path
          required: true
          schema:
            type: string
            format: uuid
      responses:
        "200":
          description: User found
          content:
            application/json:
              schema:
                $ref: "#/components/schemas/UserResponse"
        "401":
          $ref: "#/components/responses/Unauthorized"
        "404":
          $ref: "#/components/responses/NotFound"
        "500":
          $ref: "#/components/responses/InternalServerError"
```

---

## Flow 1 — Write from scratch given a use case

Given a use case (from the product-spec skill or a description), generate the spec in this order:

1. Define the request schema in `components/schemas`
2. Define the response schema in `components/schemas`
3. Define error responses in `components/responses` (or reuse existing ones)
4. Write the path and operation
5. Add `operationId` — camelCase, verb + noun: `registerUser`, `getOrderById`, `cancelOrder`
6. Add at least one `example` per request body
7. Add security requirement if the endpoint requires authentication

### operationId naming

```
GET    /users           → listUsers
GET    /users/{id}      → getUserById
POST   /users           → createUser / registerUser
PUT    /users/{id}      → replaceUser
PATCH  /users/{id}      → updateUser
DELETE /users/{id}      → deleteUser
POST   /orders/{id}/cancel → cancelOrder
```

---

## Flow 2 — Generate from existing code

When generating a spec from an existing Express service:

1. Read `framework/http/routes/` to identify all registered endpoints
2. Read `framework/http/handlers/` to extract Zod schemas (input DTOs)
3. Read `application/dtos/` to extract output DTOs
4. Read `domain/errors/` to identify domain errors and map to HTTP status codes
5. Generate the spec following the conventions above
6. Cross-check: every endpoint in the routes must appear in the spec

---

## Flow 3 — Review and validate existing spec

Check in this order:

- [ ] Version is `3.1.0`
- [ ] Every endpoint has an `operationId`
- [ ] Every endpoint has at least `400`, `500` responses (or appropriate subset)
- [ ] No inline schemas that appear more than once — extract to `components/schemas`
- [ ] All IDs are `string` + `format: uuid`, not `integer`
- [ ] All timestamps are `string` + `format: date-time`
- [ ] All enums have a `description` explaining what each value means
- [ ] Every `POST`/`PUT`/`PATCH` has a request body with at least one `example`
- [ ] Security scheme defined and applied where required
- [ ] Path naming follows conventions (lowercase, hyphen-separated, plural nouns)

---

## Keeping the spec in sync

The spec in `docs/specs/` is the source of truth for the service's HTTP interface. It must be updated whenever:

- A new endpoint is added
- An existing endpoint's request or response schema changes
- An endpoint is removed or deprecated (use `deprecated: true`, never delete)
- A new error response is added

This is enforced in the claude-code skill Flow: implement a new use case — step 8 documentation.

After updating the spec, sync to Notion under `[Product name] — Spec / OpenAPI`.
