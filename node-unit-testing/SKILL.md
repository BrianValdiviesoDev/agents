---
name: unit-testing
description: Use this skill when writing unit tests for domain and application layers — entities, value objects, use cases, and domain services using Jest and TypeScript.
---

# Skill: Unit Testing — Jest + TypeScript

Use this skill when writing unit tests for the domain and application layers of any Node.js service. Covers entities, value objects, domain services, and use cases. Infrastructure and framework layers are covered by the integration-testing skill.

---

## Setup

### Dependencies

```bash
npm install --save-dev jest @types/jest ts-jest
```

### jest.config.ts

```typescript
import type { Config } from "jest";

const config: Config = {
  preset: "ts-jest",
  testEnvironment: "node",
  rootDir: ".",
  testMatch: ["<rootDir>/tests/unit/**/*.test.ts"],
  collectCoverageFrom: [
    "src/domain/**/*.ts",
    "src/application/**/*.ts",
    "!src/**/*.d.ts",
  ],
  coverageThresholds: {
    global: {
      lines: 80,
      functions: 80,
      branches: 75,
    },
  },
  clearMocks: true,
};

export default config;
```

### package.json scripts

```json
"scripts": {
  "test": "jest",
  "test:watch": "jest --watch",
  "test:coverage": "jest --coverage"
}
```

---

## Test file structure

```
tests/
  unit/
    domain/
      entities/
        User.test.ts
        Order.test.ts
      value-objects/
        Email.test.ts
        Money.test.ts
      services/
        PricingService.test.ts
    application/
      use-cases/
        RegisterUser.test.ts
        CancelOrder.test.ts
```

One test file per source file. Test file path mirrors source file path under `tests/unit/`.

---

## What to test and what not to test

### Test in unit tests

- Entity creation — valid inputs, invalid inputs that throw domain errors
- Entity methods — state transitions, business rules
- Value object creation — validation, normalization
- Value object equality
- Domain service logic
- Use case orchestration — happy path, error paths, all branches

### Do NOT test in unit tests

- Repository implementations — that's integration testing
- HTTP handlers — that's integration or e2e testing
- External services — mock them
- Private methods — test through the public interface

---

## Domain layer tests

### Entity tests

Test three things: successful creation, invalid input rejection, and method behaviour.

```typescript
// tests/unit/domain/entities/User.test.ts
import { User } from "../../../src/domain/entities/User";
import { Email } from "../../../src/domain/value-objects/Email";
import { UserId } from "../../../src/domain/value-objects/UserId";
import { InvalidNameError } from "../../../src/domain/errors/InvalidNameError";

describe("User", () => {
  const validId = UserId.create("550e8400-e29b-41d4-a716-446655440000");
  const validEmail = Email.create("brian@example.com");

  describe("create", () => {
    it("creates a user with valid inputs", () => {
      const user = User.create(validId, validEmail, "Brian");

      expect(user.id).toBe(validId);
      expect(user.email).toBe(validEmail);
      expect(user.name).toBe("Brian");
    });

    it("throws InvalidNameError when name is empty", () => {
      expect(() => User.create(validId, validEmail, "")).toThrow(
        InvalidNameError,
      );
    });

    it("throws InvalidNameError when name is only whitespace", () => {
      expect(() => User.create(validId, validEmail, "   ")).toThrow(
        InvalidNameError,
      );
    });
  });

  describe("rename", () => {
    it("returns a new User with the updated name", () => {
      const user = User.create(validId, validEmail, "Brian");
      const renamed = user.rename("Brian Updated");

      expect(renamed.name).toBe("Brian Updated");
      expect(renamed.id).toBe(validId); // immutability check
    });

    it("throws InvalidNameError when new name is empty", () => {
      const user = User.create(validId, validEmail, "Brian");
      expect(() => user.rename("")).toThrow(InvalidNameError);
    });
  });
});
```

### Value object tests

Test creation, validation, normalization, and equality.

```typescript
// tests/unit/domain/value-objects/Email.test.ts
import { Email } from "../../../src/domain/value-objects/Email";
import { InvalidEmailError } from "../../../src/domain/errors/InvalidEmailError";

describe("Email", () => {
  describe("create", () => {
    it("creates an Email from a valid address", () => {
      const email = Email.create("Brian@Example.COM");
      expect(email.value).toBe("brian@example.com"); // normalized to lowercase
    });

    it("throws InvalidEmailError when address has no @", () => {
      expect(() => Email.create("notanemail")).toThrow(InvalidEmailError);
    });

    it("throws InvalidEmailError when address is empty", () => {
      expect(() => Email.create("")).toThrow(InvalidEmailError);
    });
  });

  describe("equals", () => {
    it("returns true for two emails with the same value", () => {
      const a = Email.create("brian@example.com");
      const b = Email.create("brian@example.com");
      expect(a.equals(b)).toBe(true);
    });

    it("returns false for two emails with different values", () => {
      const a = Email.create("brian@example.com");
      const b = Email.create("other@example.com");
      expect(a.equals(b)).toBe(false);
    });
  });
});
```

---

## Application layer tests — use cases

Use cases depend on interfaces (repositories, ports). Mock them with `jest.fn()`. Never use real implementations.

### Pattern: mock with jest.fn()

```typescript
// tests/unit/application/use-cases/RegisterUser.test.ts
import { RegisterUser } from "../../../src/application/use-cases/RegisterUser";
import { UserRepository } from "../../../src/domain/repositories/UserRepository";
import { EmailSender } from "../../../src/application/ports/EmailSender";
import { IdGenerator } from "../../../src/application/ports/IdGenerator";
import { UserAlreadyExistsError } from "../../../src/application/errors/UserAlreadyExistsError";
import { User } from "../../../src/domain/entities/User";
import { Email } from "../../../src/domain/value-objects/Email";

describe("RegisterUser", () => {
  let useCase: RegisterUser;
  let userRepository: jest.Mocked<UserRepository>;
  let emailSender: jest.Mocked<EmailSender>;
  let idGenerator: jest.Mocked<IdGenerator>;

  beforeEach(() => {
    userRepository = {
      findByEmail: jest.fn(),
      save: jest.fn(),
      findById: jest.fn(),
    };

    emailSender = {
      send: jest.fn(),
    };

    idGenerator = {
      generate: jest
        .fn()
        .mockReturnValue("550e8400-e29b-41d4-a716-446655440000"),
    };

    useCase = new RegisterUser(userRepository, emailSender, idGenerator);
  });

  describe("execute", () => {
    const validDto = { email: "brian@example.com", name: "Brian" };

    it("creates and saves a new user when email is not taken", async () => {
      userRepository.findByEmail.mockResolvedValue(null);
      userRepository.save.mockResolvedValue(undefined);
      emailSender.send.mockResolvedValue(undefined);

      const result = await useCase.execute(validDto);

      expect(result.email).toBe("brian@example.com");
      expect(result.name).toBe("Brian");
      expect(userRepository.save).toHaveBeenCalledTimes(1);
    });

    it("sends a welcome email after saving the user", async () => {
      userRepository.findByEmail.mockResolvedValue(null);
      userRepository.save.mockResolvedValue(undefined);
      emailSender.send.mockResolvedValue(undefined);

      await useCase.execute(validDto);

      expect(emailSender.send).toHaveBeenCalledWith(
        expect.objectContaining({
          to: "brian@example.com",
          template: "welcome",
        }),
      );
    });

    it("throws UserAlreadyExistsError when email is already registered", async () => {
      const existingUser = User.create(
        { value: "123" } as any,
        Email.create("brian@example.com"),
        "Brian",
      );
      userRepository.findByEmail.mockResolvedValue(existingUser);

      await expect(useCase.execute(validDto)).rejects.toThrow(
        UserAlreadyExistsError,
      );
    });

    it("does not save or send email when user already exists", async () => {
      userRepository.findByEmail.mockResolvedValue({} as User);

      await expect(useCase.execute(validDto)).rejects.toThrow();

      expect(userRepository.save).not.toHaveBeenCalled();
      expect(emailSender.send).not.toHaveBeenCalled();
    });

    it("propagates unexpected repository errors", async () => {
      userRepository.findByEmail.mockRejectedValue(
        new Error("DB connection lost"),
      );

      await expect(useCase.execute(validDto)).rejects.toThrow(
        "DB connection lost",
      );
    });
  });
});
```

---

## Rules

**Arrange / Act / Assert** — every test follows this structure. No exceptions.

**One assertion per test** — each test verifies one thing. If a test needs 5 `expect` calls to verify a single behaviour (e.g. all fields of a returned object), that is acceptable. If it is testing two different behaviours, split it.

**Test behaviour, not implementation** — test what the code does, not how it does it. Avoid asserting on internal state, private fields, or implementation details that could change without breaking the contract.

**Descriptive test names** — use the pattern `it('[does something] when [condition]')`. Reading the test name alone should tell you what is being verified.

**`beforeEach` for mocks** — always reset and recreate mocks in `beforeEach`. Never share mock state between tests.

**`clearMocks: true` in jest config** — already set in the config above. Clears call counts and instances between tests automatically.

**Never mock the unit under test** — only mock dependencies. If you find yourself mocking the use case to test the use case, something is wrong.

**Cover all branches** — for every `if`, there must be a test for the truthy path and the falsy path. For every `throw`, there must be a test that triggers it.

---

## Running tests

```bash
npm test                  # run all unit tests once
npm run test:watch        # watch mode — re-runs on file change
npm run test:coverage     # run with coverage report
```

Coverage report is generated in `coverage/`. The threshold is 80% lines and functions — if a PR drops below this, the pipeline fails.

---

## When generating unit tests with this skill

1. Read the source file completely before writing any test
2. Identify all public methods and their signatures
3. For each method, list: happy path, all validation errors, all edge cases
4. Write tests in this order: domain entities → value objects → domain services → use cases
5. For use cases, create the mock objects in `beforeEach` before writing any test case
6. After writing, verify: every domain error class has at least one test that triggers it
7. Run `npm test` and confirm all tests pass before marking done
