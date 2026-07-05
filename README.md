# Claude Code Context Statusline

A tiny, dependency-light [statusline](https://docs.claude.com/en/docs/claude-code/statusline) for [Claude Code](https://claude.com/claude-code): a colored bar showing how full your context window is, the exact token count, the session's lines changed, and the model — all on one line.

![Claude Code context statusline shown in green, yellow, and red states](docs/statusline.svg)

```
[████████████████████░░░░░░░░░░] 67%  668k/1.0M  +5742/-226  Opus 4.8
```

The bar turns **green** below 50%, **yellow** past half, and **red** past 80% — so you can feel a compaction coming before it happens.

## Why

Claude Code already tracks context usage internally, but the default statusline doesn't surface it as an at-a-glance bar. This renders the numbers Claude Code hands every statusline command — it doesn't estimate anything.

One subtlety it gets right: it reads the **cumulative** `context_window.total_input_tokens`, not `current_usage.input_tokens` (which is only the *last* message and reads as a tiny, wrong number like `2`). The token count always agrees with the bar.

## Requirements

- `bash`
- [`jq`](https://jqlang.github.io/jq/) (`brew install jq` / `apt install jq`)

## Install

```bash
mkdir -p ~/.claude/hooks
curl -o ~/.claude/hooks/statusline.sh \
  https://raw.githubusercontent.com/Palmerschallon/claude-code-context-statusline/main/statusline.sh
chmod +x ~/.claude/hooks/statusline.sh
```

Then add to `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "/absolute/path/to/.claude/hooks/statusline.sh"
  }
}
```

Restart Claude Code (or start a new session) and the bar appears.

## Configuration

The right-hand segment is set by the `STATUSLINE_EXTRA` environment variable:

| Value   | Shows                                   | Best for            |
|---------|-----------------------------------------|---------------------|
| `lines` | session lines changed (`+added/-removed`) | subscription plans (default) |
| `cost`  | API-equivalent dollar cost               | pay-per-token API billing |
| `none`  | nothing                                  | minimalists         |

On a subscription plan the dollar cost is meaningless (it's the API-equivalent price you're *not* paying), which is why `lines` is the default.

## How it works

Claude Code pipes a JSON payload to the statusline command on stdin every render. This script reads:

- `context_window.used_percentage` → bar + color
- `context_window.total_input_tokens` / `context_window_size` → token count (with a percentage-derived fallback for older versions)
- `cost.total_lines_added` / `total_lines_removed` → lines segment
- `cost.total_cost_usd` → cost segment
- `model` → model name (handles both the string and object shapes)

## License

MIT
