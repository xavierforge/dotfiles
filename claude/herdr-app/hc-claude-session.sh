#!/bin/bash

# Remember which Claude Code session runs in which herdr-core terminal, so
# hc-claude-restore can resume it after a reboot.
#
# SessionStart: label the terminal with claude.session=<id> and
#               claude.holder=<ids of the live holders, one of which owns the program>.
# SessionEnd:   drop the labels when the user quit Claude on purpose. A session
#               killed by shutdown ends with another reason and keeps them.
#
# Usage (from ~/.claude/settings.json hooks): hc-claude-session.sh start|end

action=${1:-}
input=$(cat)

[[ -n ${HC_TERMINAL_ID:-} ]] || exit 0
command -v hc >/dev/null && command -v jq >/dev/null || exit 0

# Subagents share the terminal with the session that started them.
[[ -z $(jq -r '.agent_id // empty' <<<"$input") ]] || exit 0

# Only the Claude in the terminal's foreground counts: a nested `claude -p`
# started by a script or another agent must not take over the label.
foreground=$(hc get "$HC_TERMINAL_ID" --json 2>/dev/null | jq -r '.foreground.pid // empty')
[[ -n $foreground ]] || exit 0
pid=$$ owns=0
while [[ -n $pid && $pid -gt 1 ]]; do
  if [[ $pid == "$foreground" ]]; then
    owns=1
    break
  fi
  pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
done
(( owns )) || exit 0

case $action in
  start)
    session=$(jq -r '.session_id // empty' <<<"$input")
    [[ -n $session ]] || exit 0
    holder=$(hc server status --json 2>/dev/null | jq -r '[.holders[].instance] | join(",")')
    hc label "$HC_TERMINAL_ID" "claude.session=$session" "claude.holder=$holder" >/dev/null 2>&1
    ;;
  end)
    case $(jq -r '.reason // empty' <<<"$input") in
      prompt_input_exit | logout)
        hc label "$HC_TERMINAL_ID" claude.session= claude.holder= >/dev/null 2>&1
        ;;
    esac
    ;;
esac
exit 0
