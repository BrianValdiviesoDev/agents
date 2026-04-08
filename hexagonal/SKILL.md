# Skill: Clean Architecture / Hexagonal

Use this skill whenever you are creating, reviewing, or refactoring any service or application in Brian's projects. This skill defines the canonical layer structure, naming conventions, dependency rules, and file organization that ALL code must follow.

---

## Layer structure

Every service has exactly four layers, in this order from inside out:

```
domain/          ← core business logic, zero dependencies
application/     ← use cases, orchestrates domain
infrastructure/  ← external adapters (DB, HTTP clients, queues, etc.)
framework/       ← entry points (HTTP handlers, CLI, consumers, DI wiring)
```

### Dependency rule (non-negotiable)

Dependencies point INWARD only:

```
framework → infrastructure → application → domain
```

- `domain` imports NOTHING from other layers
- `application` imports only from `domain`
- `infrastructure` imports from `application` and `domain`
- `framework` imports from everything — this is the composition root

Violation of this rule is a hard error. If you find yourself importing `infrastructure` from `application`, you need an interface in `domain` and an implementation in `infrastructure`.

---

## Domain layer

Contains: entities, value objects, domain events, repository interfaces, domain services, domain errors.

### Rules

- No framework imports (no Express, no NestJS decorators, no TypeORM entities)
- No I/O — no database calls, no HTTP, no filesystem
- No async unless the domain logic itself is async (rare)
- Errors are domain-specific classes, never HTTP status codes

### File naming

```
domain/
  entities/
    User.ts              # class User { ... }
    Order.ts
  value-objects/
    Email.ts             # class Email { private constructor(...) }
    Money.ts
  events/
    UserRegistered.ts    # class UserRegistered implements DomainEvent
  repositories/
    UserRepository.ts    # interface UserRepository { findById(...): Promise<User> }
  services/
    PricingService.ts    # domain service (stateless logic across entities)
  errors/
    UserNotFoundError.ts
    InvalidEmailError.ts
```

### Entity example

```typescript
// domain/entities/User.ts
export class User {
  private constructor(
    public readonly id: UserId,
    public readonly email: Email,
    private _name: string,
  ) {}

  static create(id: UserId, email: Email, name: string): User {
    if (!name.trim()) throw new InvalidNameError(name);
    return new User(id, email, name);
  }

  rename(name: string): User {
    if (!name.trim()) throw new InvalidNameError(name);
    return new User(this.id, this.email, name);
  }
}
```

### Value object example

```typescript
// domain/value-objects/Email.ts
export class Email {
  private constructor(readonly value: string) {}

  static create(raw: string): Email {
    if (!raw.includes("@")) throw new InvalidEmailError(raw);
    return new Email(raw.toLowerCase());
  }
}
```

---

## Application layer

Contains: use cases (one class per use case), DTOs (input/output), application errors, ports (interfaces for infrastructure services like email sender, event bus).

### Rules

- One file per use case, named after the action: `RegisterUser.ts`, `CancelOrder.ts`
- Use cases receive a DTO in, return a DTO out — never expose domain entities to the outside
- Dependencies are injected via constructor (interfaces, never concrete classes)
- No HTTP, no framework-specific code

### File naming

```
application/
  use-cases/
    RegisterUser.ts
    GetUserById.ts
    CancelOrder.ts
  dtos/
    RegisterUserDto.ts
    UserResponseDto.ts
  ports/
    EmailSender.ts       # interface EmailSender { send(...): Promise<void> }
    EventBus.ts
  errors/
    UserAlreadyExistsError.ts
```

### Use case example

```typescript
// application/use-cases/RegisterUser.ts
export class RegisterUser {
  constructor(
    private readonly users: UserRepository,
    private readonly emailSender: EmailSender,
    private readonly idGenerator: IdGenerator,
  ) {}

  async execute(dto: RegisterUserDto): Promise<UserResponseDto> {
    const existing = await this.users.findByEmail(Email.create(dto.email));
    if (existing) throw new UserAlreadyExistsError(dto.email);

    const user = User.create(
      this.idGenerator.generate(),
      Email.create(dto.email),
      dto.name,
    );

    await this.users.save(user);
    await this.emailSender.send({ to: dto.email, template: "welcome" });

    return UserResponseDto.fromDomain(user);
  }
}
```

---

## Infrastructure layer

Contains: repository implementations, HTTP clients, ORM models, queue adapters, cache adapters, email provider implementations.

### Rules

- Every class here implements an interface defined in `domain` or `application`
- ORM models are separate from domain entities — never use TypeORM/Prisma decorators on domain entities
- File name: `[InterfaceName]Impl.ts` or `[Technology][InterfaceName].ts`

### File naming

```
infrastructure/
  repositories/
    PostgresUserRepository.ts    # implements UserRepository
    RedisSessionRepository.ts
  http-clients/
    StripePaymentClient.ts       # implements PaymentGateway
  orm/
    UserOrmModel.ts              # Prisma/TypeORM model — separate from domain entity
    mappers/
      UserMapper.ts              # ORM model ↔ domain entity
  email/
    SendgridEmailSender.ts       # implements EmailSender
  events/
    RabbitMQEventBus.ts          # implements EventBus
```

---

## Framework layer

Contains: HTTP route handlers, DI container wiring, server bootstrap, CLI commands, queue consumers.

### Rules

- This is the only layer that knows about the framework (Express, Fastify, NestJS, etc.)
- Dependency injection wiring lives here — this is the composition root
- Handlers are thin: validate input → call use case → map output to HTTP response
- No business logic here

### File naming

```
framework/
  http/
    routes/
      user.routes.ts
    handlers/
      RegisterUserHandler.ts
    middlewares/
      auth.middleware.ts
    server.ts
  di/
    container.ts             # wires everything together
  cli/
    commands/
      seed.command.ts
  consumers/
    UserEventsConsumer.ts
```

### Handler example

```typescript
// framework/http/handlers/RegisterUserHandler.ts
export class RegisterUserHandler {
  constructor(private readonly useCase: RegisterUser) {}

  async handle(req: Request, res: Response): Promise<void> {
    const dto = RegisterUserSchema.parse(req.body); // validate — throws if invalid
    const result = await this.useCase.execute(dto);
    res.status(201).json(result);
  }
}
```

---

## Project root structure

```
src/
  domain/
  application/
  infrastructure/
  framework/
  index.ts             # entry point — imports framework/di/container.ts

tests/
  unit/
    domain/
    application/
  integration/
    infrastructure/
  e2e/

docs/
  adr/                 # Architecture Decision Records

docker-compose.yml
CLAUDE.md
```

---

## Common anti-patterns to reject

| Anti-pattern                             | Why it's wrong                          | Fix                                                      |
| ---------------------------------------- | --------------------------------------- | -------------------------------------------------------- |
| Repository returning ORM model           | Leaks infrastructure into domain        | Add mapper, return domain entity                         |
| Use case importing from `infrastructure` | Breaks dependency rule                  | Define port interface in `application`                   |
| HTTP status codes in domain errors       | Domain doesn't know about HTTP          | Domain throws `UserNotFoundError`, framework maps to 404 |
| Business logic in handler                | Framework layer is entry point only     | Move logic to use case                                   |
| `any` in domain or application           | Loses type safety where it matters most | Define proper types                                      |
| Passing `req` object to use case         | Couples use case to framework           | Map to DTO in handler first                              |

---

## When generating code with this skill

1. Always start from the domain — entities and value objects first
2. Define repository interfaces in domain before implementing them in infrastructure
3. Write the use case before the handler
4. Generate the DI wiring in `framework/di/container.ts` last
5. If a dependency is unclear, default to constructor injection with an interface
6. Never skip the mapper between ORM model and domain entity
