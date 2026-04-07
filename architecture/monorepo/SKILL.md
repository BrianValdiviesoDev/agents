# Skill: Monorepo with Git Submodules

Use this skill when creating, modifying, or working within a monorepo of microservices. Defines the canonical structure, git submodule conventions, scripts, and CLAUDE.md hierarchy.

---

## Philosophy

A monorepo here is an **organisational container**, not a coupled workspace. Each service — including every frontend — is fully independent: its own repo, its own git history, its own dependencies, its own deployment pipeline. The monorepo root holds only infrastructure config, documentation, and scripts. Nothing in the root knows about the internals of any service.

Services communicate over the network (HTTP, queues). They do NOT share code. If two services need the same concept, they each define it independently in their own domain layer. Duplication at the source code level is intentional — it preserves autonomy and avoids coupling through shared libraries.

---

## Repository structure

```
[product-name]/                   ← monorepo root (organisational container)
  services/
    [service-a]/                  ← git submodule — independent microservice
    [service-b]/                  ← git submodule — independent microservice
    [service-go]/                 ← git submodule — independent microservice (Go)
  frontends/
    [web]/                        ← git submodule — independent frontend
    [admin]/                      ← git submodule — independent frontend
  infra/
    docker-compose.yml            ← full local stack (all services)
    docker-compose.dev.yml        ← dev overrides (hot reload, debug ports)
    .env.example                  ← all env vars with descriptions, no secrets
  docs/
    architecture.md               ← C4 Level 1 and Level 2
    adr/
    diagrams/
    specs/
  scripts/
    bootstrap.sh                  ← init submodules + install deps in each service
    update-all.sh                 ← pull latest on all submodules
    status.sh                     ← show git status of all submodules
  .gitmodules
  .github/
    workflows/
  CLAUDE.md
  README.md
```

### Rules

- Every service and every frontend is a submodule — no exceptions
- `infra/`, `docs/`, `scripts/` are NOT submodules — they belong to the root
- No `package.json`, `go.mod`, or any runtime file at the root
- No shared code between services — each service owns its domain entirely
- Frontends live under `frontends/` — they are services too, just UI-facing

---

## Git submodules — conventions

### Adding a submodule

```bash
# Always SSH, never HTTPS
git submodule add git@github.com:[org]/[service-name].git services/[service-name]
git submodule add git@github.com:[org]/[web].git frontends/[web]
```

### .gitmodules canonical structure

```ini
[submodule "services/service-a"]
  path = services/service-a
  url = git@github.com:[org]/service-a.git
  branch = main

[submodule "services/service-b"]
  path = services/service-b
  url = git@github.com:[org]/service-b.git
  branch = main

[submodule "frontends/web"]
  path = frontends/web
  url = git@github.com:[org]/web.git
  branch = main
```

Always declare `branch = main` explicitly — without it submodules track a detached HEAD and commits get lost.

### First clone

```bash
git clone --recurse-submodules git@github.com:[org]/[product-name].git
```

If already cloned without submodules:

```bash
git submodule update --init --recursive
```

### Daily update — pull everything

```bash
git pull
git submodule update --remote --merge
```

### Committing a submodule change

Two commits required: one inside the submodule, one in the root to advance the pointer.

```bash
# 1. Commit inside the submodule
cd services/service-a
git add .
git commit -m "feat: add user registration endpoint"
git push

# 2. Advance the pointer in the root
cd ../..
git add services/service-a
git commit -m "chore: update service-a pointer"
git push
```

**Always push the submodule before the root.** If the root points to a commit that does not exist on the remote, CI fails and other developers get empty submodule directories.

### Common pitfalls

| Pitfall                      | Symptom                               | Fix                                                         |
| ---------------------------- | ------------------------------------- | ----------------------------------------------------------- |
| Detached HEAD                | Changes lost after `submodule update` | `cd services/service-a && git checkout main` before working |
| Root pushed before submodule | CI fails with missing commit          | Push submodule first, always                                |
| Stale pointer                | Local works, CI gets old code         | `git submodule update --remote --merge`                     |
| Empty submodule dir          | Freshly cloned, service dir is empty  | `git submodule update --init --recursive`                   |
| Accidental root `git add .`  | Unwanted pointer bumps                | Always review `git status` from root before staging         |

---

## scripts/bootstrap.sh

Single command for a new developer to get the full environment running:

```bash
#!/bin/bash
set -e

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

echo "→ Initialising submodules..."
git submodule update --init --recursive

echo "→ Installing dependencies..."
for dir in services/*/ frontends/*/; do
  [ -d "$dir" ] || continue

  if [ -f "$dir/package.json" ]; then
    echo "  npm install — $dir"
    (cd "$dir" && npm install)

  elif [ -f "$dir/go.mod" ]; then
    echo "  go mod download — $dir"
    (cd "$dir" && go mod download)
  fi
done

echo "→ Setting up env..."
if [ ! -f infra/.env ]; then
  cp infra/.env.example infra/.env
  echo "  Created infra/.env — fill in secrets before starting"
fi

echo ""
echo "✓ Done. Start the stack with:"
echo "  bash scripts/up.sh"
```

---

## scripts/update-all.sh

```bash
#!/bin/bash
set -e

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

echo "→ Pulling root..."
git pull

echo "→ Updating all submodules to tracked branch tip..."
git submodule update --remote --merge

echo "→ Status:"
bash "$(dirname "$0")/status.sh"
```

---

## scripts/status.sh

Quick overview of where each submodule is:

```bash
#!/bin/bash

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

echo "Submodule status:"
git submodule foreach --quiet '
  branch=$(git rev-parse --abbrev-ref HEAD)
  ahead=$(git rev-list @{u}..HEAD --count 2>/dev/null || echo "?")
  behind=$(git rev-list HEAD..@{u} --count 2>/dev/null || echo "?")
  dirty=$(git status --porcelain | wc -l | tr -d " ")
  printf "  %-30s  branch=%-12s  ahead=%-3s  behind=%-3s  dirty=%s\n" \
    "$name" "$branch" "$ahead" "$behind" "$dirty"
'
```

---

## scripts/up.sh and down.sh

```bash
# scripts/up.sh
#!/bin/bash
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
docker compose -f "$REPO_ROOT/infra/docker-compose.yml" up -d "$@"

# scripts/up-dev.sh
#!/bin/bash
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
docker compose \
  -f "$REPO_ROOT/infra/docker-compose.yml" \
  -f "$REPO_ROOT/infra/docker-compose.dev.yml" \
  up -d "$@"

# scripts/down.sh
#!/bin/bash
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
docker compose -f "$REPO_ROOT/infra/docker-compose.yml" down "$@"

# scripts/logs.sh
#!/bin/bash
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
docker compose -f "$REPO_ROOT/infra/docker-compose.yml" logs -f "$@"
```

All scripts accept passthrough args (`"$@"`) so you can do `bash scripts/logs.sh service-a`.

---

## CLAUDE.md hierarchy

### Root CLAUDE.md — product context and cross-cutting rules

```markdown
# [Product name] — CLAUDE.md

## What this is

[One paragraph: what the product does, who it's for, current phase.]

## Architecture

Microservices. Each service is fully independent — its own repo, dependencies,
and deployment. Services communicate over HTTP or message queues. No shared code.

## Repository layout

| Path                | Type      | Responsibility             |
| ------------------- | --------- | -------------------------- |
| services/service-a  | submodule | [bounded context]          |
| services/service-b  | submodule | [bounded context]          |
| services/service-go | submodule | [bounded context]          |
| frontends/web       | submodule | [UI — who uses it]         |
| infra/              | root      | Docker Compose, env config |
| docs/               | root      | C4 diagrams, ADRs, specs   |
| scripts/            | root      | bootstrap, update, status  |

## Cross-cutting conventions

- Node.js services: TypeScript 5, Clean Architecture — see @brian-skills/architecture/hexagonal
- Go services: standard layout, no shared packages
- All documentation: C4 methodology — see @brian-skills/docs/diagrams
- No shared libraries between services — each service defines its own types

## Skills active in this project

- @brian-skills/architecture/hexagonal
- @brian-skills/architecture/monorepo
- @brian-skills/docs/diagrams

## What NOT to do

- Never commit directly to main in any submodule — feature branches and PRs
- Never create shared code between services
- Never push the root pointer before pushing the submodule
- Never run `git add .` from root without reviewing what pointers are moving
```

### Per-service CLAUDE.md — service-specific context

Each submodule has its own `CLAUDE.md` at its root. It is standalone — the service repo is used independently of the monorepo.

````markdown
# [Service name] — CLAUDE.md

## What this service does

[One paragraph: bounded context, responsibilities, what it explicitly does NOT do.]

## Tech stack

- Runtime: Node.js 22 / TypeScript 5 (or Go 1.23)
- Framework: [Express / Fastify / net/http]
- Database: [PostgreSQL / none]
- Queue: [RabbitMQ / none]

## Layer structure

Follows @brian-skills/architecture/hexagonal.
Layers: domain / application / infrastructure / framework

## Domain concepts

[Main entities and value objects owned by this service.]

## Service interfaces

- Exposes: [REST endpoints or events published]
- Consumes: [events or APIs from other services]

## Environment variables

| Variable     | Description                  | Required |
| ------------ | ---------------------------- | -------- |
| PORT         | HTTP port                    | Yes      |
| DATABASE_URL | PostgreSQL connection string | Yes      |

## Running locally (standalone)

```bash
npm install
cp .env.example .env
npm run dev
```
````

## What NOT to do

- [service-specific constraints — e.g. "never call service-b directly, use the queue"]

```

---

## When generating a monorepo with this skill

1. Create the root repo on GitHub first — empty, no README
2. Create each service repo on GitHub — also empty
3. Clone the root locally, create the `infra/`, `docs/`, `scripts/` structure
4. Add submodules with `git submodule add` — services first, then frontends
5. Generate all scripts in `scripts/` and make them executable (`chmod +x`)
6. Generate `infra/docker-compose.yml` with all services
7. Write root `CLAUDE.md` — this is the map of the whole system
8. Commit and push the root scaffolding
9. Enter each submodule and generate its own scaffolding + `CLAUDE.md` independently
```
