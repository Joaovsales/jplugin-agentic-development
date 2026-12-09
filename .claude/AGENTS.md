# Available Subagents

> This file documents agents available for Claude Code (`.claude/agents/`) and other AI coding tools.
> In Claude Code, agents are invoked via the Agent tool with `subagent_type`.

## Claude Code Agents (`.claude/agents/`)

### Planning & Architecture
| Agent | Purpose |
|-------|---------|
| `planner` | Spec writing, task breakdown, requirements interview, architecture decisions |

### Development
| Agent | Purpose |
|-------|---------|
| `builder` | Implements, fixes or diagnoses a delegated slice; the brief names the work type (`builder.md` lists them) |
| `frontend-design-validator` | Validate UI against design reference documents |

### Quality & Security / Design
| Agent | Purpose |
|-------|---------|
| `code-reviewer` | Post-implementation quality review — Clean Code, SOLID, bugs |
| `security-reviewer` | OWASP checks, injection vectors, auth flows, data exposure |
| `software-design-expert-review` | Read-only APOSD structural review — depth, leakage, coupling, unknown unknowns, error design |
| `test-engineer` | Read-only test adequacy review against the spec's acceptance criteria and interface (Review job) |

### Utilities
| Agent | Purpose |
|-------|---------|
| `context-document-optimizer` | Compress large docs for token-efficient AI context |

---

## Usage in Claude Code

The Agent tool accepts a `subagent_type` matching the filename in `.claude/agents/` (without `.md`):

```
subagent_type: "planner"
subagent_type: "builder"
subagent_type: "code-reviewer"
subagent_type: "security-reviewer"
```

For agents not in `.claude/agents/`, use `general-purpose` and describe the role in the prompt.

## Delegation Guidelines

- **One task per agent** — focused context produces better outputs
- **Chain agents** — design → implement → review → security scan
- **Reference files explicitly** — use @filename or provide full paths in the prompt
- **Validate outputs** — always check agent work before moving to the next step
