#!/bin/bash
# Pins n8n to N8N_VERSION before `npm ci`. The lockfile is updated rather than dropped, so
# only the dependencies that differ get resolved, and --before keeps out anything published
# shortly after the release.

set -euo pipefail

[ -z "${N8N_VERSION:-}" ] && exit 0

if [[ ! "$N8N_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo " !     N8N_VERSION must be an exact version such as 2.50.12, got: $N8N_VERSION" >&2
  exit 1
fi

current=$(node -p 'require("./package-lock.json").packages["node_modules/n8n"].version')
if [ "$current" = "$N8N_VERSION" ]; then
  echo "-----> n8n $N8N_VERSION already in package-lock.json"
  exit 0
fi

published=$(npm view "n8n@$N8N_VERSION" "time[$N8N_VERSION]")
if [ -z "$published" ]; then
  echo " !     n8n@$N8N_VERSION not found on npm" >&2
  exit 1
fi

# A release's internal packages (n8n-core, n8n-nodes-base...) can be published up to ~20
# minutes after n8n itself, and a dependency can be published a few minutes after a package
# that requires it (tldts 7.5.6 before tldts-core 7.5.6). Widen the window until it resolves.
for hours in 1 24 168; do
  before=$(node -e 'console.log(new Date(Date.parse(process.argv[1]) + process.argv[2] * 3600e3).toISOString())' "$published" "$hours")
  echo "-----> Pinning n8n $current -> $N8N_VERSION (dependencies published before $before)"
  if npm install --package-lock-only --ignore-scripts --save-exact --before="$before" "n8n@$N8N_VERSION"; then
    exit 0
  fi
done

echo " !     Unable to resolve n8n@$N8N_VERSION dependencies" >&2
exit 1
