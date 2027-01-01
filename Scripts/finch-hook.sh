#!/usr/bin/env bash
set -euo pipefail

PORT="${FINCH_PORT:-27182}"
BASE="http://127.0.0.1:${PORT}"

cmd="${1:-health}"
shift || true

json_string() {
  local value="${1-}" i octet character escaped
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  for ((i = 1; i < 32; i++)); do
    printf -v octet '\\%03o' "$i"
    printf -v character '%b' "$octet"
    printf -v escaped '\\u%04x' "$i"
    value="${value//"$character"/$escaped}"
  done
  printf '"%s"' "$value"
}

post_json() {
  curl -fsS -X POST "${BASE}$1" \
    -H 'Content-Type: application/json' --data-binary @-
  echo
}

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
    if [[ ! "$tokens" =~ ^(0|[1-9][0-9]*)$ ]]; then
      echo "tokensUsed must be a nonnegative integer" >&2
      exit 2
    fi
    printf '{"agent":%s,"session":%s,"status":%s,"detail":%s,"tokensUsed":%s}' \
      "$(json_string "$agent")" "$(json_string "$session")" "$(json_string "$status")" \
      "$(json_string "$detail")" "$tokens" | post_json /api/agent/event
    ;;
  event-json)
    post_json /api/agent/event
    ;;
  approve)
    agent="${1:-Claude Code}"
    tool="${2:-Bash}"
    command_text="${3:-echo hello}"
    cwd="${4:-$PWD}"
    printf '{"agent":%s,"tool":%s,"command":%s,"cwd":%s,"wait":true}' \
      "$(json_string "$agent")" "$(json_string "$tool")" "$(json_string "$command_text")" \
      "$(json_string "$cwd")" | post_json /api/agent/approval
    ;;
  usage)
    provider="${1:-Claude Code}"
    session_pct="${2:-0.45}"
    weekly_pct="${3:-0.30}"
    reset_label="${4:-2h 后重置}"
    for fraction in "$session_pct" "$weekly_pct"; do
      if [[ ! "$fraction" =~ ^-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)?$ ]]; then
        echo "Usage percentages must be JSON numbers" >&2
        exit 2
      fi
    done
    printf '{"provider":%s,"sessionPercent":%s,"weeklyPercent":%s,"resetLabel":%s}' \
      "$(json_string "$provider")" "$session_pct" "$weekly_pct" "$(json_string "$reset_label")" \
      | post_json /api/agent/usage
    ;;
  *)
    echo "Usage: $0 {health|event|event-json|approve|usage} ..." >&2
    exit 1
    ;;
esac
