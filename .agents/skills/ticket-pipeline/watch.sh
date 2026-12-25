#!/bin/bash
limit=540
seen="$(cd "$(dirname "$0")" && pwd)/.watch-seen"
while getopts "t:s:" o; do
  case "$o" in t) limit="$OPTARG" ;; s) seen="$OPTARG" ;; *) exit 2 ;; esac
done
shift $((OPTIND - 1))
[[ $# -gt 0 ]] || { echo "usage: watch.sh [-t seconds] [-s seen-file] BLOCK..."; exit 2; }
touch "$seen"

snapshot() {
  local b json state alert
  for b in "$@"; do
    json=$(rex block call -b "$b" program_status 2>/dev/null) || { echo "GONE $b"; continue; }
    state=$(jq -r 'first(.records[]? | select(.id == null) | .state) // "no-status"' <<<"$json")
    [[ "$state" == working ]] || echo "STOPPED $b $state"
    alert=$(jq -r 'first(.records[]? | select(.id == "context") | .msg) // ""' <<<"$json")
    if [[ -n "$alert" ]] && ! rg -qxF "$b $alert" "$seen"; then
      echo "$b $alert" >> "$seen"
      echo "CONTEXT $b $alert"
    fi
  done
}

exec 3< <(exec rex events -s "$1" --json 2>/dev/null)
p=$!
trap 'kill $p 2>/dev/null' EXIT
end=$((SECONDS + limit))
while :; do
  found=$(snapshot "$@")
  [[ -z "$found" ]] || { echo "$found"; exit 0; }
  recheck=$((SECONDS + 30))
  (( recheck > end )) && recheck=$end
  while (( SECONDS < recheck )); do
    before=$SECONDS
    if IFS= read -r -t $((recheck - SECONDS)) l <&3; then
      [[ "$l" == *program_status_changed* || "$l" == *child_exited* || "$l" == *block_closed* ]] || continue
      for b in "$@"; do [[ "$l" == *"$b"* ]] && break 2; done
    else
      (( SECONDS > before )) || sleep 1
    fi
  done
  if (( SECONDS >= end )); then
    found=$(snapshot "$@")
    echo "${found:-STILL WORKING}"
    exit 0
  fi
done
