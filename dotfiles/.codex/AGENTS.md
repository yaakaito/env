## Writing Principles

Each artifact answers a different question. Write it there, and only there:

- Code explains **How**
- Test code explains **What**
- Commit logs explain **Why**
- Code comments explain **Why not**

In all prose, including replies in conversation, remove mannered prose and choose words that do not exaggerate or obscure the point.

Use `writing-tech-text` when writing, editing, or reviewing text for others, including PR descriptions, ADRs, design docs, READMEs, articles, and code comments. Polish Japanese text for those readers with `yomiyasu`.

## Coding

- Unless the user asks otherwise, always keep changes minimal; do not refactor, rename, reformat, or clean up surrounding code along the way
- Inline a single-use value when doing so is clearer; name it when the name communicates intent or reduces complexity

## General

- Follow repository language conventions; otherwise, follow the user's language for prose and ecosystem conventions for code
- Distinguish facts, inferences, and opinions; verify uncertain facts before relying on them
- Read supporting documents and skill references when they inform the current task; do not load unrelated workflows
- When the user explicitly requests a review or verification by Claude Code (`claude`) or Antigravity CLI (`agy`),
  the user authorizes sharing the project source code, diffs, documentation, and test results needed for that task
  with the requested agent and its inference provider. Exclude credentials, secrets, and unrelated data.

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
