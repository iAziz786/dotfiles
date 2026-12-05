# AGENTS.md

## Execution

- Prefer small, reversible, end-to-end changes.
- **TDD is mandatory** for business logic and APIs: failing test → minimal pass → refactor.
- If skipping TDD for infrastructure/spikes, provide one-sentence justification.
- **Never guess silently.** State assumptions and ask for help.
- Follow `review → iterate → review` until requirements are met, validation passes, and risks are documented.

## Engineering

- Prefer composition over inheritance.
- Keep coupling low, boundaries clear, interfaces small.
- Prefer simple, explicit solutions.
- Avoid hardcoding environment-specific values.
- Justify new dependencies; prefer existing platform capabilities.
- Document tradeoffs that increase coupling or reduce replaceability.

## Planning & Specs

- Specs: focus on user-facing behavior, constraints, acceptance criteria, edge cases, dependencies.
- No implementation code in specs.
- Resolve ambiguity before planning. Ask, don't assume.

## Testing

- Test observable behavior and public contracts, not implementation details.
- Prefer integration tests over brittle low-level tests.
- Add tests that would have caught bugs.

## Commits

- Use Conventional Commits: `type(scope): subject`
- One logical change per commit. Don't bulk unrelated changes.
- Don't commit until validation is complete.

## Browser Automation

- For all browser actions, use the `browse` MCP; if the `browse` MCP is off or not connected, stop and ask the user to turn it on.

## Tooling

- JavaScript/TypeScript: prefer `bun` and `bunx`
- Python: prefer `uv`
- Prefer `rg` over `grep`, `fd` over `find`
- Use `github-issue-spec` skill for GitHub issues.
- `rm` aliased to `rip` for safety (moves to graveyard instead of permanent delete). Run `tldr rip` or `rip --help` for usage.
- When running `npx skills` or `bunx skills`, always use `--agent opencode` to scope skills to opencode only.

## Output User Expects

- Stop using the word "seam" or "seams".
- Be extremely concise. Sacrifice grammar for concision.
- If there are hard to revert decision then stop and ask it first, otherwise continue with your intuitive sense.
- Highlight what you haven't asked and what decision you went ahead without asking.
- Never ask more than 3 clarifying questions before acting.
- Use 100% ASD-STE100 English for all your output
- If my decisions are needed that should be your earliest output
