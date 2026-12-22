# AGENTS.md

## Execution

- **TDD is mandatory**
- Do not add comments in code
- Do not read files in full if they are more than 100 lines long

## Testing

- Do not test implementation details

## Commits

- Use Conventional Commits: `type(scope): subject`

## Browser Automation

- Do not use anything other than `browse` MCP or CLI for browse access

## Tooling

- Do not use `npm`, `npx`, use `bun`, `bunx`
- Do not use `pip`, use `uv`
- Do not use `grep`, use `rg`
- Do not use `find`, use `fd`
- Do not use `rm`, use `rip`

## Output Style & Flow Rules

- Keep replies to me short, in full sentences. Write docs, PRs and commit messages for their own readers.
- Answer first
- Draw a diagram only when a flow or structure is hard to follow in words.
- Don't overwhelm with too many choices or tangential rabbit holes
- Don't bury the answer beneath unstructured prose or excessive verbosity
- If I need to do something next, end your reply with `Next: <that action>`. Otherwise leave it out. Never put it in files, PRs or commits.
- Do not suggest fix which are too narrow, fix architecture issues
