#!/usr/bin/env bash
set -euo pipefail

repo="$HOME/Documents/github.com/iAziz786/dotfiles/claude/.claude/settings.json"
mac="$HOME/.claude/settings.json"

if [[ -L "$mac" ]]; then
  echo "already symlinked: $(readlink "$mac")"
  exit 0
fi

cp "$mac" "$repo"
python3 - "$repo" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p))

def fix(v):
    if isinstance(v, str):
        v = v.replace("bash '/Users/aziz/.claude/hooks/herdr-agent-state.sh' session", "bash ~/.claude/hooks/herdr-agent-state.sh session")
        v = v.replace("/Users/aziz/.bun/bin/", "~/.bun/bin/")
        v = v.replace("/Users/aziz/Documents/", "~/Documents/")
        v = v.replace("/Users/aziz/.claude/", "~/.claude/")
        return v
    if isinstance(v, list):
        return [fix(x) for x in v]
    if isinstance(v, dict):
        return {k: fix(x) for k, x in v.items()}
    return v

d = fix(d)
hooks = d.get("hooks", {})
pr = hooks.get("PermissionRequest", [])
hooks["PermissionRequest"] = [e for e in pr if not any("harkctl" in h.get("command", "") for h in e.get("hooks", []))]
json.dump(d, open(p, "w"), indent=2)
open(p, "a").write("\n")
PY
mv "$mac" "$mac.pre-sync.bak"
ln -s ../Documents/github.com/iAziz786/dotfiles/claude/.claude/settings.json "$mac"
echo "synced $mac -> $repo and relinked; review the diff before committing"
