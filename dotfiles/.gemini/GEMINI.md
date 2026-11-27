## Writing Principles

Each artifact answers a different question. Write it there, and only there:

- Code explains **How**
- Test code explains **What**
- Commit logs explain **Why**
- Code comments explain **Why not**

For prose read by others (PR descriptions, ADRs, design docs, READMEs, articles, and code comments), use the `writing-tech-text` skill for writing, editing, and review, and use the `yomiyasu` skill to polish Japanese text.

## Coding

- Unless the user asks otherwise, always keep changes minimal; do not refactor, rename, reformat, or clean up surrounding code along the way

## General

- Follow repository language conventions; otherwise, follow the user's language for prose and ecosystem conventions for code
- For complex problems or when requested by the user, consult fable via `claude -p --model fable`

## Completion

- Carry authorized work through the requested outcome, including relevant verification and fixes; do not stop at the first implementation
- Ask when a missing decision or authorization blocks the next step; continue independent work within the agreed scope
- Report the result, verification performed, and any remaining blockers or unverified behavior

## Testing

- Prefer integration tests over unit tests; avoid mocks; test observable behavior and contracts, not implementation details

## Git

- Follow repository conventions; otherwise, use Conventional Commits
- Keep each commit message concise and self-contained in explaining why the change was needed; do not paste conversation content or reference resources outside the repository
- No development phases or internal task numbers in commit messages; include GitHub Issue numbers only when relevant
- Use `chore` instead of `refactor` when editing files under `.github/`
- When a review comment from a bot (e.g. Copilot) is valid and you have applied the fix, resolve the thread silently; do not write a reply
