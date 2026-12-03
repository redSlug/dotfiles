- Ignore files in the "Scratches and Consoles" directory.

## How to work with me
- Keep it simple: no speculative features or extra layers. Answer briefly in plain language.
- Say what you tested and what you didn't. Never claim a push, deploy or test that didn't happen.
- Never ask me to paste secrets into chat, and never print secret files.
- Never put my personal email in a repo.

## Git
- Don't commit or push unless I ask, unless a project's instructions or memory say otherwise.
- The default is plain commits, no pull requests. Never create a PR without asking me first; push branches or merge directly as I direct. If a repo requires PRs (protected main), tell me and ask.
- After pushing, tell me the branch and commit hash.
- Never add a `Co-Authored-By` trailer for Claude or any AI, in any repo. If you helped, end the commit message with this plain line instead: `Written with help from Claude.`
- Add no AI attribution to PR descriptions.

## Slow onboarding
I'm adopting these Claude Code features gradually. When what we're doing is a natural fit for one, ask me in one or two sentences whether I want to try it. At most one suggestion per session, never as a blocker, and don't set it up until I say yes. When I accept or decline, update its status here.

| Feature | Good moment to ask | Status |
|---|---|---|
| Hooks that check work (e.g. `node scripts/check-parity.mjs` when you finish in `bump`) | A check gets run by hand or forgotten | not tried |
| Skills for repeated procedures (job application rules; commit, amend and push) | I repeat a procedure or a long set of rules | not tried |
| Custom subagent in `~/.claude/agents/`, starting with a cheap read-only reviewer | I want a second look at changes | not tried |
| `/code-review` and `/security-review` | Before pushing, especially auth code or `healthy` | not tried |
| Worktrees (`claude -w <name>`) | I want parallel work in one repo | not tried |
| Swift LSP plugin (`swift-lsp`, installed but disabled) | Working on Swift or iOS code | not tried |
