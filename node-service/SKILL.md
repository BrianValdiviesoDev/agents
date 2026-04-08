---
name: node-service
description: Use this skill when creating a new Node.js microservice from scratch. Generates full project structure with Express, TypeScript, Winston, Morgan, Zod, Prisma or Mongoose, Dockerfile, and Clean Architecture.
---

# Skill: Node.js Service — Express + TypeScript

Use this skill when creating a new Node.js microservice from scratch. Generates the full project structure following Clean Architecture (see @brian-skills/architecture/hexagonal), with Express, TypeScript, Winston + Morgan logging, and optionally Prisma (PostgreSQL) or Mongoose (MongoDB).

---

## Stack

| Concern        | Library                              |
| -------------- | ------------------------------------ |
| Runtime        | Node.js 22                           |
| Language       | TypeScript 5                         |
| HTTP framework | Express 5                            |
| Validation     | Zod                                  |
| Logging        | Winston + Morgan                     |
| Log transport  | Console (default) or Loki (optional) |
| PostgreSQL ORM | Prisma                               |
| MongoDB ODM    | Mongoose                             |
| Testing        | Jest                                 |
| Linting        | ESLint + Prettier                    |

---

## Project structure

```
[service-name]/
  src/
    domain/
      entities/
      value-objects/
      events/
      repositories/        ← interfaces only
      errors/
    application/
      use-cases/
      dtos/
      ports/               ← interfaces for infra services (email, events...)
    infrastructure/
      db/
        prisma/            ← if PostgreSQL
          schema.prisma
          client.ts        ← singleton PrismaClient
          migrations/
        mongoose/          ← if MongoDB
          connection.ts    ← singleton mongoose connection
          models/
        mappers/           ← ORM model ↔ domain entity
      repositories/        ← implements domain/repositories interfaces
      http-clients/
    framework/
      http/
        routes/
        handlers/
        middlewares/
          auth.middleware.ts      ← placeholder, not implemented by this skill
          error.middleware.ts     ← global error handler
          request-id.middleware.ts
      di/
        container.ts       ← composition root
      server.ts            ← Express app factory
      app.ts               ← entry point: creates server, starts listening
  tests/
    unit/
      domain/
      application/
    integration/
      infrastructure/
  .env.example
  .env                     ← gitignored
  .eslintrc.json
  .prettierrc
  tsconfig.json
  package.json
  CLAUDE.md
```

---

## package.json

```json
{
  "name": "@[org]/[service-name]",
  "version": "0.1.0",
  "private": true,
  "engines": { "node": ">=22" },
  "scripts": {
    "dev": "tsx watch src/framework/app.ts",
    "build": "tsc --project tsconfig.json",
    "start": "node dist/framework/app.js",
    "test": "jest",
    "test:watch": "jest --watch",
    "test:coverage": "jest --coverage",
    "lint": "eslint src --ext .ts",
    "format": "prettier --write src"
  },
  "dependencies": {
    "express": "^5.0.0",
    "zod": "^3.23.0",
    "winston": "^3.13.0",
    "morgan": "^1.10.0",
    "winston-loki": "^6.1.0",
    "uuid": "^10.0.0"
  },
  "devDependencies": {
    "@types/express": "^5.0.0",
    "@types/morgan": "^1.9.9",
    "@types/node": "^22.0.0",
    "@types/uuid": "^10.0.0",
    "tsx": "^4.15.0",
    "typescript": "^5.5.0",
    "jest": "^29.0.0",
    "@types/jest": "^29.0.0",
    "ts-jest": "^29.0.0",

    "eslint": "^9.0.0",
    "prettier": "^3.3.0"
  }
}
```

Add Prisma deps if using PostgreSQL:

```json
"dependencies": { "prisma": "^5.0.0", "@prisma/client": "^5.0.0" }
```

Add Mongoose deps if using MongoDB:

```json
"dependencies": { "mongoose": "^8.5.0" }
```

---

## tsconfig.json

```json
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "outDir": "dist",
    "rootDir": "src",
    "strict": true,
    "esModuleInterop": true,
    "skipLibCheck": true,
    "resolveJsonModule": true,
    "declaration": true,
    "declarationMap": true,
    "sourceMap": true
  },
  "include": ["src"],
  "exclude": ["node_modules", "dist", "tests"]
}
```

---

## Logger — Winston + Morgan

### src/framework/logger.ts

This is a singleton. Import it everywhere — never instantiate Winston directly.

```typescript
import winston from "winston";
import LokiTransport from "winston-loki";

const { combine, timestamp, json, colorize, simple } = winston.format;

const isDevelopment = process.env.NODE_ENV !== "production";
const lokiEnabled = process.env.LOKI_HOST !== undefined;

const transports: winston.transport[] = [];

// Console transport — always active in development, optional in production
if (isDevelopment || !lokiEnabled) {
  transports.push(
    new winston.transports.Console({
      format: isDevelopment
        ? combine(colorize(), simple())
        : combine(timestamp(), json()),
    }),
  );
}

// Loki transport — active when LOKI_HOST is set
if (lokiEnabled) {
  transports.push(
    new LokiTransport({
      host: process.env.LOKI_HOST!,
      labels: {
        service: process.env.SERVICE_NAME ?? "unknown",
        env: process.env.NODE_ENV ?? "development",
      },
      json: true,
      format: combine(timestamp(), json()),
      onConnectionError: (err) => console.error("Loki connection error:", err),
    }),
  );
}

export const logger = winston.createLogger({
  level: process.env.LOG_LEVEL ?? "info",
  format: combine(timestamp(), json()),
  defaultMeta: { service: process.env.SERVICE_NAME ?? "unknown" },
  transports,
});
```

### Environment variables for logging

```bash
NODE_ENV=development          # 'production' enables JSON-only console output
LOG_LEVEL=info                # debug | info | warn | error
SERVICE_NAME=service-a        # label injected in every log line
LOKI_HOST=http://localhost:3100  # if absent, Loki transport is disabled
```

When `LOKI_HOST` is not set the service logs to console only — no code change needed.

---

## Morgan integration

Morgan logs HTTP requests. It is wired into Express as a middleware and uses the Winston logger as its write stream so all logs go through the same pipeline.

### src/framework/http/middlewares/morgan.middleware.ts

```typescript
import morgan, { StreamOptions } from "morgan";
import { logger } from "../../logger.js";

const stream: StreamOptions = {
  write: (message) => logger.http(message.trim()),
};

const skip = () => process.env.NODE_ENV === "test";

export const morganMiddleware = morgan(
  process.env.NODE_ENV === "production" ? "combined" : "dev",
  { stream, skip },
);
```

Morgan uses `combined` format in production (full Apache log format) and `dev` in development (coloured, concise). In test environment it is skipped entirely to keep test output clean.

---

## Request ID middleware

Injects a unique `X-Request-Id` header into every request. Use it in every log line inside handlers so you can trace a full request across log entries.

### src/framework/http/middlewares/request-id.middleware.ts

```typescript
import { Request, Response, NextFunction } from "express";
import { v4 as uuidv4 } from "uuid";

export const requestIdMiddleware = (
  req: Request,
  res: Response,
  next: NextFunction,
): void => {
  const id = (req.headers["x-request-id"] as string) ?? uuidv4();
  req.headers["x-request-id"] = id;
  res.setHeader("X-Request-Id", id);
  next();
};
```

---

## Global error handler

### src/framework/http/middlewares/error.middleware.ts

```typescript
import { Request, Response, NextFunction } from "express";
import { ZodError } from "zod";
import { logger } from "../../logger.js";

// Extend this map with your own domain error classes
const HTTP_STATUS: Record<string, number> = {
  NotFoundError: 404,
  UnauthorizedError: 401,
  ForbiddenError: 403,
  ConflictError: 409,
};

export const errorMiddleware = (
  err: Error,
  req: Request,
  res: Response,
  _next: NextFunction,
): void => {
  const requestId = req.headers["x-request-id"] as string;

  if (err instanceof ZodError) {
    res.status(400).json({
      error: "ValidationError",
      message: "Invalid request body",
      details: err.flatten().fieldErrors,
      requestId,
    });
    return;
  }

  const status = HTTP_STATUS[err.constructor.name] ?? 500;

  if (status >= 500) {
    logger.error(err.message, { error: err.stack, requestId });
  } else {
    logger.warn(err.message, { errorType: err.constructor.name, requestId });
  }

  res.status(status).json({
    error: err.constructor.name,
    message: status < 500 ? err.message : "Internal server error",
    requestId,
  });
};
```

Map domain errors to HTTP status codes here, in the framework layer. Domain errors never contain status codes.

---

## Express server factory

### src/framework/server.ts

```typescript
import express, { Express } from "express";
import { morganMiddleware } from "./http/middlewares/morgan.middleware.js";
import { requestIdMiddleware } from "./http/middlewares/request-id.middleware.js";
import { errorMiddleware } from "./http/middlewares/error.middleware.js";
import { registerRoutes } from "./http/routes/index.js";
import { Container } from "./di/container.js";

export function createServer(container: Container): Express {
  const app = express();

  // Core middlewares
  app.use(express.json());
  app.use(express.urlencoded({ extended: true }));
  app.use(requestIdMiddleware);
  app.use(morganMiddleware);

  // Health check — before auth middlewares
  app.get("/health", (_req, res) => res.json({ status: "ok" }));

  // Routes
  registerRoutes(app, container);

  // Error handler — must be last
  app.use(errorMiddleware);

  return app;
}
```

### src/framework/app.ts

```typescript
import { logger } from "./logger.js";
import { createServer } from "./server.js";
import { Container } from "./di/container.js";

const PORT = parseInt(process.env.PORT ?? "3000", 10);

async function main(): Promise<void> {
  const container = await Container.build();
  const app = createServer(container);

  app.listen(PORT, () => {
    logger.info(`Service started`, { port: PORT, env: process.env.NODE_ENV });
  });
}

main().catch((err) => {
  logger.error("Failed to start service", { error: err });
  process.exit(1);
});
```

---

## DI container

### src/framework/di/container.ts

Wire all dependencies here. This is the only place that instantiates concrete classes.

```typescript
import { RegisterUser } from "../../application/use-cases/RegisterUser.js";
import { PostgresUserRepository } from "../../infrastructure/repositories/PostgresUserRepository.js";
import { prismaClient } from "../../infrastructure/db/prisma/client.js";

export class Container {
  readonly registerUser: RegisterUser;

  private constructor() {
    const userRepository = new PostgresUserRepository(prismaClient);
    this.registerUser = new RegisterUser(userRepository);
  }

  static async build(): Promise<Container> {
    // Run any async init here (e.g. DB connection checks)
    return new Container();
  }
}
```

---

## Database setup

### PostgreSQL — Prisma

```typescript
// src/infrastructure/db/prisma/client.ts
import { PrismaClient } from "@prisma/client";

export const prismaClient = new PrismaClient({
  log:
    process.env.NODE_ENV === "development"
      ? ["query", "warn", "error"]
      : ["warn", "error"],
});
```

```prisma
// src/infrastructure/db/prisma/schema.prisma
generator client {
  provider = "prisma-client-js"
}

datasource db {
  provider = "postgresql"
  url      = env("DATABASE_URL")
}
```

### MongoDB — Mongoose

```typescript
// src/infrastructure/db/mongoose/connection.ts
import mongoose from "mongoose";
import { logger } from "../../../framework/logger.js";

export async function connectMongo(): Promise<void> {
  const uri = process.env.MONGODB_URI;
  if (!uri) throw new Error("MONGODB_URI is not set");

  await mongoose.connect(uri);
  logger.info("MongoDB connected", { uri: uri.replace(/\/\/.*@/, "//***@") });

  mongoose.connection.on("error", (err) =>
    logger.error("MongoDB error", { error: err }),
  );
  mongoose.connection.on("disconnected", () =>
    logger.warn("MongoDB disconnected"),
  );
}
```

---

## .env.example

```bash
# Service
NODE_ENV=development
PORT=3000
SERVICE_NAME=service-name

# Logging
LOG_LEVEL=info
LOKI_HOST=                    # leave empty to disable Loki, e.g. http://loki:3100

# Database — include only what this service uses
DATABASE_URL=postgresql://user:password@localhost:5432/dbname
MONGODB_URI=mongodb://localhost:27017/dbname
```

---

## Route and handler pattern

### src/framework/http/routes/user.routes.ts

```typescript
import { Router } from "express";
import { RegisterUserHandler } from "../handlers/RegisterUserHandler.js";
import { Container } from "../../di/container.js";

export function userRoutes(container: Container): Router {
  const router = Router();
  const handler = new RegisterUserHandler(container.registerUser);

  router.post("/users", handler.handle.bind(handler));

  return router;
}
```

### src/framework/http/routes/index.ts

```typescript
import { Express } from "express";
import { Container } from "../../di/container.js";
import { userRoutes } from "./user.routes.js";

export function registerRoutes(app: Express, container: Container): void {
  app.use("/api/v1", userRoutes(container));
}
```

### src/framework/http/handlers/RegisterUserHandler.ts

```typescript
import { Request, Response, NextFunction } from "express";
import { z } from "zod";
import { RegisterUser } from "../../../application/use-cases/RegisterUser.js";

const RegisterUserSchema = z.object({
  email: z.string().email(),
  name: z.string().min(1),
});

export class RegisterUserHandler {
  constructor(private readonly useCase: RegisterUser) {}

  async handle(req: Request, res: Response, next: NextFunction): Promise<void> {
    try {
      const dto = RegisterUserSchema.parse(req.body); // throws ZodError if invalid
      const result = await this.useCase.execute(dto);
      res.status(201).json(result);
    } catch (err) {
      next(err); // all errors — ZodError, domain errors, unexpected — go to errorMiddleware
    }
  }
}
```

---

## Dockerfile

Multi-stage build: `builder` compiles TypeScript, `production` runs the compiled output on a minimal image. The final image contains no TypeScript compiler, no source files, and no dev dependencies.

```dockerfile
# ── Stage 1: build ──────────────────────────────────────────────────────────
FROM node:22-alpine AS builder

WORKDIR /app

COPY package*.json ./
RUN npm ci

COPY tsconfig.json ./
COPY src ./src

RUN npm run build

# Prune dev dependencies after build
RUN npm prune --production

# ── Stage 2: production ──────────────────────────────────────────────────────
FROM node:22-alpine AS production

ENV NODE_ENV=production

WORKDIR /app

# Non-root user for security
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

COPY --from=builder --chown=appuser:appgroup /app/node_modules ./node_modules
COPY --from=builder --chown=appuser:appgroup /app/dist ./dist
COPY --from=builder --chown=appuser:appgroup /app/package.json ./package.json

USER appuser

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1

CMD ["node", "dist/framework/app.js"]
```

If the service uses Prisma, add the migration step between stages:

```dockerfile
# After COPY --from=builder lines, before USER appuser:
COPY --from=builder --chown=appuser:appgroup /app/src/infrastructure/db/prisma ./prisma

# Change CMD to run migrations before starting:
CMD ["sh", "-c", "npx prisma migrate deploy && node dist/framework/app.js"]
```

---

## .dockerignore

```
node_modules
dist
.env
.env.*
!.env.example
coverage
.git
*.md
tests
```

---

## When generating a service with this skill

1. Scaffold the full directory structure first — empty files are fine
2. Generate `package.json`, `tsconfig.json`, `.env.example` and config files
3. Generate `Dockerfile` and `.dockerignore`
4. Generate `framework/logger.ts` — everything else depends on it
5. Generate middlewares: `request-id`, `morgan`, `error` — in that order
6. Generate `framework/server.ts` and `framework/app.ts`
7. Generate `framework/di/container.ts` as a skeleton — fill in as use cases are built
8. Generate database setup (Prisma schema OR Mongoose connection) based on the service's needs — never both unless explicitly required
9. Generate domain layer (entities, value objects, repository interfaces) for the first use case
10. Generate application layer (use case, DTOs)
11. Generate infrastructure layer (repository implementation, mappers)
12. Wire everything in `container.ts`
13. Write `CLAUDE.md` for the service
