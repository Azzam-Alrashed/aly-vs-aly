# agent-starter

Starter for agent-ready projects: CLAUDE.md, mise tasks, a Claude Stop hook that runs checks, gitleaks pre-commit, and CI.

## Use
1. `gh repo create my-app --private --template Azzam-Alrashed/agent-starter --clone`
2. `cd my-app && pre-commit install && mise install`
3. Fill in CLAUDE.md and the `test`/`lint` tasks in mise.toml.
