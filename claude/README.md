# Claude Code setup

Two-line, colored status line: folder, git branch + dirty count, model, effort,
thinking, session minutes, and 5h / weekly / context usage bars (green < 50%,
yellow < 80%, red above) with time until limits reset.

`./install` symlinks `statusline-command.sh`, `CLAUDE.md` (global instructions) and
`settings.json` into `~/.claude/`. On a machine that already has the last two as
regular files, move them aside first. This repo is public: keep secrets and
personal details out of both.

Requires `jq` (`brew install jq`).
