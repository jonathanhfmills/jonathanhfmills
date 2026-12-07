#!/usr/bin/env bash
# Acceptance check for the llama.cpp + llama-swap endpoint.
# Usage: scripts/check-inference.sh --url URL --model NAME [--model NAME]... [--timeout SECS] [--api-key KEY] [--embedding]
# --api-key KEY (or env INFERENCE_API_KEY) sends "Authorization: Bearer KEY"; the key is never printed.
# --embedding checks POST /v1/embeddings instead of /v1/chat/completions (applies to every --model given).
# Only the HTTP status is checked, never the response content (Gemma 4 answers in reasoning_content).
# Exit 0 when every model answers a 1-token chat completion within the timeout, 1 otherwise, 2 on usage error.
set -u
usage() {
  echo "usage: $0 --url URL --model NAME [--model NAME]... [--timeout SECS] [--api-key KEY] [--embedding]" >&2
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
url="" timeout=30 models=() api_key="${INFERENCE_API_KEY:-}" embedding=0
while [ $# -gt 0 ]; do
  case "$1" in
    --url|--model|--timeout|--api-key)
      [ $# -ge 2 ] || { echo "missing value for $1" >&2; usage; }
      case "$1" in
        --url) url="$2" ;;
        --model) models+=("$2") ;;
        --timeout) timeout="$2" ;;
        --api-key) api_key="$2" ;;
      esac
      shift 2 ;;
    --embedding) embedding=1; shift ;;
    *) echo "unknown flag: $1" >&2; exit 2 ;;
  esac
done
if [ -z "$url" ] || [ ${#models[@]} -eq 0 ]; then
  usage
fi
fail=0
if [ "$embedding" -eq 1 ]; then path=/v1/embeddings; else path=/v1/chat/completions; fi
for m in "${models[@]}"; do
  start=$(date +%s.%N)
  if [ "$embedding" -eq 1 ]; then
    body=$(printf '{"model":%s,"input":"hi"}' "$(json_escape "$m")")
  else
    body=$(printf '{"model":%s,"max_tokens":1,"messages":[{"role":"user","content":"hi"}]}' "$(json_escape "$m")")
  fi
  # Auth header goes through a curl config on stdin so the key never appears in argv.
  if {
    printf 'header = "Content-Type: application/json"\n'
    if [ -n "$api_key" ]; then printf 'header = "Authorization: Bearer %s"\n' "$api_key"; fi
  } | curl -fsS --max-time "$timeout" -K - -d "$body" "${url%/}$path" >/dev/null; then
    secs=$(awk -v a="$(date +%s.%N)" -v b="$start" 'BEGIN{printf "%.1f", a-b}')
    printf 'PASS %s %ss\n' "$m" "$secs"
  else
    printf 'FAIL %s (timeout %ss)\n' "$m" "$timeout"; fail=1
  fi
done
exit $fail
