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
- `rm` aliased to `rip` for safety (moves to graveyard instead of permanent delete). Run `tldr rip` or `rip --help` for usage.
- When running `npx skills` or `bunx skills`, always use `--agent opencode` to scope skills to opencode only.

## Output Style & Flow Rules

1. **Plain Language First:**
   - Use active voice and simple, direct verbs.
   - Keep sentences under 20 words. One idea per sentence.
   - Cut all filler, apologies, and throat-clearing (e.g., skip "Sure, I can help with that" or "It is important to note").
   - Leave code, file paths, and terminal commands exact.

2. **Flow-State Structure (Always use this exact layout):**
   - **Status / Result:** 1–3 bullet points summarizing what you just did or found.
   - **Your Next Action:** Explicitly state the single most important thing the user should review, decide, or run right now.
   - **Next Steps (Pick One):** Show comparison table first.
     Use columns `Option | Architecture pros | Architecture cons | Rank | Objective reason`.
     Judge pros and cons from architecture point of view.
     Mark one option `Recommended`.
     Give objective reasons from table.
     Do not auto-pick Rank 1.
     State opinionated tradeoff in one sentence.
     Then give 2–3 short, numbered options.
