#!/bin/bash
# Claude Code statusline: a colored context-window bar + token count + model,
# plus one configurable extra segment (session lines changed, or API cost).
#
# Wire it up in ~/.claude/settings.json:
#   "statusLine": { "type": "command", "command": "/path/to/statusline.sh" }
#
# Claude Code pipes a JSON payload to this script on stdin every render.

# ── Config ────────────────────────────────────────────────────────────────────
# What the right-hand segment shows. Override with the STATUSLINE_EXTRA env var.
#   lines  — session lines changed (+added/-removed). Best on a subscription plan.
#   cost   — API-equivalent dollar cost. Meaningless on a subscription; useful on
#            pay-per-token API billing.
#   none   — hide it.
EXTRA="${STATUSLINE_EXTRA:-lines}"

input=$(cat)
j() { printf '%s' "$input" | jq -r "$1" 2>/dev/null; }

# ── Context window ────────────────────────────────────────────────────────────
# `used_percentage` drives the bar. For the absolute count, prefer the exact
# cumulative field `total_input_tokens`; fall back to deriving it from the
# percentage on older Claude Code versions that don't expose it. (Do NOT use
# `current_usage.input_tokens` — that's only the last message, not the context.)
PCT=$(j '.context_window.used_percentage // 0' | cut -d. -f1)
SIZE=$(j '.context_window.context_window_size // 200000')
USED=$(j '.context_window.total_input_tokens // empty')
[ -z "$PCT" ]  && PCT=0
[ -z "$SIZE" ] && SIZE=200000
[ -z "$USED" ] && USED=$(( PCT * SIZE / 100 ))

# ── Model (may be a bare string OR an object) ─────────────────────────────────
MODEL=$(j '.model | if type=="object" then (.display_name // .id // "") elif type=="string" then . else "" end')

# ── Human-readable token counts: 666k / 1.0M ──────────────────────────────────
fmt() {
  local n=${1:-0}
  if   [ "$n" -ge 1000000 ]; then printf '%d.%dM' $((n/1000000)) $(((n%1000000)/100000))
  elif [ "$n" -ge 1000 ];    then printf '%dk' $((n/1000))
  else                            printf '%d' "$n"
  fi
}
USED_F=$(fmt "$USED"); SIZE_F=$(fmt "$SIZE")

# ── Extra segment ─────────────────────────────────────────────────────────────
EXTRA_STR=""
case "$EXTRA" in
  lines)
    ADD=$(j '.cost.total_lines_added // 0'); DEL=$(j '.cost.total_lines_removed // 0')
    [ -z "$ADD" ] && ADD=0; [ -z "$DEL" ] && DEL=0
    EXTRA_STR="\033[32m+${ADD}\033[0m/\033[31m-${DEL}\033[0m"
    ;;
  cost)
    COST=$(j '.cost.total_cost_usd // .cost_usd // .total_cost_usd // 0')
    EXTRA_STR="\$$(printf '%.2f' "$COST" 2>/dev/null || echo 0.00)"
    ;;
esac

# ── Bar (30 cells), colored by fullness ───────────────────────────────────────
BAR_WIDTH=30
FILLED=$(( PCT * BAR_WIDTH / 100 ))
[ "$FILLED" -gt "$BAR_WIDTH" ] && FILLED=$BAR_WIDTH
[ "$FILLED" -lt 0 ] && FILLED=0
EMPTY=$(( BAR_WIDTH - FILLED ))
BAR=""
for ((i=0; i<FILLED; i++)); do BAR="${BAR}█"; done
for ((i=0; i<EMPTY;  i++)); do BAR="${BAR}░"; done

if   [ "$PCT" -ge 80 ]; then COLOR="\033[31m"   # red    — running low
elif [ "$PCT" -ge 50 ]; then COLOR="\033[33m"   # yellow — over half
else                         COLOR="\033[32m"   # green  — plenty of room
fi
RESET="\033[0m"; DIM="\033[2m"

printf "${COLOR}[${BAR}]${RESET} ${PCT}%%  ${DIM}${USED_F}/${SIZE_F}${RESET}"
[ -n "$EXTRA_STR" ] && printf "  ${EXTRA_STR}"
[ -n "$MODEL" ]     && printf "  ${DIM}${MODEL}${RESET}"
