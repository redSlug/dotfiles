# Claude Code status line

Two-line, colored status line: folder, git branch + dirty count, model, effort,
thinking, session minutes, and 5h / weekly / context usage bars (green < 50%,
yellow < 80%, red above) with time until limits reset.

`./install` symlinks `statusline-command.sh` to `~/.claude/`. Then add this to
`~/.claude/settings.json` (not symlinked, it also holds machine-local settings):

```json
"statusLine": {
  "type": "command",
  "command": "sh ~/.claude/statusline-command.sh"
}
```

Requires `jq` (`brew install jq`).
