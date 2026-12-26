#!/usr/bin/env bash
set -euo pipefail

PORT="${FINCH_PORT:-27182}"
BASE="http://127.0.0.1:${PORT}"

cmd="${1:-health}"
shift || true

case "$cmd" in
  health)
    curl -sf "${BASE}/api/health" && echo
    ;;
  event)
    agent="${1:-Claude Code}"
    session="${2:-default}"
    status="${3:-running_tool}"
    detail="${4:-Working...}"
    tokens="${5:-0}"
    curl -sf -X POST "${BASE}/api/agent/event" \
      -H 'Content-Type: application/json' \
      -d "{\"agent\":\"${agent}\",\"session\":\"${session}\",\"status\":\"${status}\",\"detail\":\"${detail}\",\"tokensUsed\":${tokens}}" && echo
    ;;
  approve)
    agent="${1:-Claude Code}"
    tool="${2:-Bash}"
    command_text="${3:-echo hello}"
    cwd="${4:-$PWD}"
    curl -sf -X POST "${BASE}/api/agent/approval" \
      -H 'Content-Type: application/json' \
      -d "{\"agent\":\"${agent}\",\"tool\":\"${tool}\",\"command\":\"${command_text}\",\"cwd\":\"${cwd}\",\"wait\":true}" && echo
    ;;
  usage)
    provider="${1:-Claude Code}"
    session_pct="${2:-0.45}"
    weekly_pct="${3:-0.30}"
    reset_label="${4:-2h 后重置}"
    curl -sf -X POST "${BASE}/api/agent/usage" \
      -H 'Content-Type: application/json' \
      -d "{\"provider\":\"${provider}\",\"sessionPercent\":${session_pct},\"weeklyPercent\":${weekly_pct},\"resetLabel\":\"${reset_label}\"}" && echo
    ;;
  *)
    echo "Usage: $0 {health|event|approve|usage} ..." >&2
    exit 1
    ;;
esac
