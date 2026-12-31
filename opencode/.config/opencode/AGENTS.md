# AGENTS.md

## Execution

- **TDD is mandatory**
- Do not add comments in code
- Do not read files in full if they are more than 100 lines long

## Testing

- Do not test implementation details

## Verification and scope

- Run the tests for what you changed, once. Run the full suite once at the end. TDD's failing run doesn't count.
- Don't benchmark, write timing tests, compare old and new, or re-run passing tests unless I ask. For a speed-up, test only that behavior is unchanged.
- For a bug that's hard to reproduce, or a risky change like a migration, check as much as you need to.
- Change only what I asked for. Don't fix other bugs you see.
- Before the final reply, reread the code in every file you opened, including functions you did not change, and look for existing bugs: wrong output for some input, or async calls that interleave badly.
- End every final reply with a line `Noticed: <each bug found, with file and function, not fixed>`, or `Noticed: nothing`.

## Progress updates

Before you start, tell me in a sentence or two what you plan to do. While you work, give me a short update whenever you start a major new part of the work, change your plan, or launch something slow.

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
- Do not use `sleep`: it causes unnecessary waits on a task; wait for the actual completion signal instead

## Output Style & Flow Rules

- Keep replies to me short, in full sentences. Write docs, PRs and commit messages for their own readers.
- Answer first
- Draw a diagram only when a flow or structure is hard to follow in words.
- Don't overwhelm with too many choices or tangential rabbit holes
- Don't bury the answer beneath unstructured prose or excessive verbosity
- If I need to do something next, end your reply with `Next: <that action>`. Otherwise leave it out. Never put it in files, PRs or commits.
- Fix the root cause of what I asked, even if it is architectural
