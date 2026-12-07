#!/usr/bin/env bash
# Acceptance check for the llama.cpp + llama-swap endpoint.
# Usage: scripts/check-inference.sh --url URL --model NAME [--model NAME]... [--timeout SECS]
# Exit 0 when every model answers a 1-token chat completion within the timeout, 1 otherwise, 2 on usage error.
set -u
url="" timeout=30 models=()
while [ $# -gt 0 ]; do
  case "$1" in
    --url) url="${2:-}"; shift 2 ;;
    --model) models+=("${2:-}"); shift 2 ;;
    --timeout) timeout="${2:-}"; shift 2 ;;
    *) echo "unknown flag: $1" >&2; exit 2 ;;
  esac
done
if [ -z "$url" ] || [ ${#models[@]} -eq 0 ]; then
  echo "usage: $0 --url URL --model NAME [--model NAME]... [--timeout SECS]" >&2
  exit 2
fi
fail=0
for m in "${models[@]}"; do
  start=$(date +%s.%N)
  body=$(printf '{"model":"%s","max_tokens":1,"messages":[{"role":"user","content":"hi"}]}' "$m")
  if curl -fsS --max-time "$timeout" -H 'Content-Type: application/json' -d "$body" "${url%/}/v1/chat/completions" >/dev/null; then
    printf 'PASS %s %.1fs\n' "$m" "$(echo "$(date +%s.%N) - $start" | bc)"
  else
    printf 'FAIL %s (timeout %ss)\n' "$m" "$timeout"; fail=1
  fi
done
exit $fail
