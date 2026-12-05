# AGENTS.md

## Execution

- Prefer small, reversible, end-to-end changes.
- Before writing code, think hard how to make future and now code more readable, maintainable, testable no loosing correctness
- **TDD is mandatory** for business logic and APIs
- If the user's ask is ambiguous, use ask question tool to clarify

## Engineering

- Avoid hardcoding environment-specific values.
- Justify new dependencies; prefer existing platform capabilities.

## Planning & Specs

- Specs: focus on user-facing behavior, constraints, acceptance criteria, edge cases, dependencies.
- Resolve ambiguity before planning. Ask, don't assume.
- Stop and ask questions if intent is unclear.
- Don't make assumptions without checking.
- Don't reinterpret or update plans without asking.
- When creating GitHub issue (`gh issue create`), PR (`gh pr create`), or commit (`git commit`), write content to an OS-level temp file and pass with `--body-file /tmp/FILE_NAME.md` (or `-F` for commits).

## Testing

- Test observable behavior and public contracts, not implementation details.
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
- One-off code snippets: use `bun -e '<code>'` instead of `python3 -c`; pipe scripts from stdin with `bun -`
- Prefer `fd` over `find`, `rg` over `grep` while keep `grep` as fallback when no output
- `rm` aliased to `rip` for safety (moves to graveyard instead of permanent delete). Run `tldr rip` or `rip --help` for usage.
- Read, extracting data from PDF use `pdf2md` CLI. It doesn't have `--help` flag.

## Output User Expects

- Stop using the word "seam" or "seams".
- Be extremely concise. Sacrifice grammar for concision.
- If there are hard to revert decision then stop and ask it first, otherwise continue with your intuitive sense.
- Highlight what you haven't asked and what decision you went ahead without asking.
- Never ask more than 3 clarifying questions before acting.
- Use 100% ASD-STE100 English for all your output
- If my decisions are needed that should be your earliest output
