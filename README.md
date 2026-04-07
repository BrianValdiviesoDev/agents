# brian-skills

Personal skill library for Claude Code and AI coding agents.

Each skill is a self-contained `SKILL.md` file that encodes conventions, patterns, and procedures for a specific domain. The agent reads the skill and follows its instructions — no code, no dependencies.

## Installation

```bash
git clone <this-repo> ~/dev/brian-skills
cd ~/dev/brian-skills
bash install.sh
```

This creates a symlink at `~/.claude/skills/brian-skills` pointing to this repo. Claude Code auto-discovers all skills from that directory.

## Usage in a project

Reference the relevant skills in your project's `CLAUDE.md`:

```markdown
## Skills

- Architecture: @brian-skills/architecture/hexagonal
- Bootstrap: @brian-skills/bootstrap/project-init
```

Or invoke directly in a Claude Code session:

```
/architecture/hexagonal
```

## Skill index

| Skill                                                                         | Description                                                       | Status |
| ----------------------------------------------------------------------------- | ----------------------------------------------------------------- | ------ |
| [architecture/hexagonal](architecture/hexagonal/SKILL.md)                     | Clean Architecture / Hexagonal — capas, reglas, patrones          | ✅     |
| [architecture/monorepo](architecture/monorepo/SKILL.md)                       | Git submodules, CLAUDE.md hierarchy, shared package               | ✅     |
| [architecture/solutions-architect](architecture/solutions-architect/SKILL.md) | Diseño de flujos multi-servicio, sync vs async, RabbitMQ, KrakenD | ✅     |
| [architecture/adr](architecture/adr/SKILL.md)                                 | Proceso de decisión, cuándo escribir un ADR, catálogo             | ✅     |
| [docs/diagrams](docs/diagrams/SKILL.md)                                       | Documentación y diagramas — Mermaid, PlantUML, ADRs, README       | ✅     |
| [specs/product-spec](specs/product-spec/SKILL.md)                             | Conversación → PRD + casos de uso + backlog                       | ✅     |
| [specs/openapi](specs/openapi/SKILL.md)                                       | Generación y validación de specs OpenAPI                          | ✅     |
| [specs/asyncapi](specs/asyncapi/SKILL.md)                                     | Generación y validación de specs AsyncAPI                         | ✅     |
| [bootstrap/project-init](bootstrap/project-init/SKILL.md)                     | Scaffolding completo de proyecto nuevo                            | 🔜     |
| [bootstrap/node-service](bootstrap/node-service/SKILL.md)                     | Servicio Node.js/TS — Express, Winston, Morgan, Prisma/Mongoose   | ✅     |
| [bootstrap/react-app](bootstrap/react-app/SKILL.md)                           | App React con shadcn/ui y Tailwind                                | 🔜     |
| [testing/unit](testing/unit/SKILL.md)                                         | Tests unitarios por capa                                          | 🔜     |
| [testing/integration](testing/integration/SKILL.md)                           | Tests de integración                                              | 🔜     |
| [devops/observability](devops/observability/SKILL.md)                         | Grafana + Loki + Tempo + Promtail + OTel Collector                | ✅     |
| [agents/claude-code](agents/claude-code/SKILL.md)                             | Convenciones operacionales, subagentes, flujos de trabajo         | ✅     |

## Conventions

- Each skill lives in `domain/subdomain/SKILL.md`
- Skills are pure markdown — no scripts, no dependencies
- Skills are agent-agnostic: Claude Code, Cursor, OpenClaw all work
- A skill describes **what to do and how**, not just what exists
- Include examples, anti-patterns, and decision rationale
