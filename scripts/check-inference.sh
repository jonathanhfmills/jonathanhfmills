#!/usr/bin/env bash
# Acceptance check for the llama.cpp + llama-swap endpoint.
# Usage: scripts/check-inference.sh --url URL --model NAME [--model NAME]... [--timeout SECS]
# Exit 0 when every model answers a 1-token chat completion within the timeout, 1 otherwise, 2 on usage error.
set -u
usage() {
  echo "usage: $0 --url URL --model NAME [--model NAME]... [--timeout SECS]" >&2
  exit 2
}
json_escape() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$1" | jq -Rs .
  else
    local s=${1//\\/\\\\}
    s=${s//\"/\\\"}
    s=${s//$'\n'/\\n}
    s=${s//$'\t'/\\t}
    s=${s//$'\r'/\\r}
    printf '"%s"' "$s"
  fi
}
url="" timeout=30 models=()
while [ $# -gt 0 ]; do
  case "$1" in
    --url|--model|--timeout)
      [ $# -ge 2 ] || { echo "missing value for $1" >&2; usage; }
      case "$1" in
        --url) url="$2" ;;
        --model) models+=("$2") ;;
        --timeout) timeout="$2" ;;
      esac
      shift 2 ;;
    *) echo "unknown flag: $1" >&2; exit 2 ;;
  esac
done
if [ -z "$url" ] || [ ${#models[@]} -eq 0 ]; then
  usage
fi
fail=0
for m in "${models[@]}"; do
  start=$(date +%s.%N)
  body=$(printf '{"model":%s,"max_tokens":1,"messages":[{"role":"user","content":"hi"}]}' "$(json_escape "$m")")
  if curl -fsS --max-time "$timeout" -H 'Content-Type: application/json' -d "$body" "${url%/}/v1/chat/completions" >/dev/null; then
    secs=$(awk -v a="$(date +%s.%N)" -v b="$start" 'BEGIN{printf "%.1f", a-b}')
    printf 'PASS %s %ss\n' "$m" "$secs"
  else
    printf 'FAIL %s (timeout %ss)\n' "$m" "$timeout"; fail=1
  fi
done
exit $fail
