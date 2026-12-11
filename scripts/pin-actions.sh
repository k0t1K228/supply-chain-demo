#!/usr/bin/env bash
# Заменяет uses: owner/repo@tag на uses: owner/repo@<sha> # tag
set -euo pipefail
for f in .github/workflows/*.yml; do
  grep -oE 'uses: [A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+@[A-Za-z0-9_.-]+' "$f" | sort -u |
  while read -r _ ref; do
    repo=${ref%@*}; tag=${ref#*@}
    [[ $tag =~ ^[0-9a-f]{40}$ ]] && continue
    sha=$(gh api "repos/$repo/commits/$tag" --jq .sha)
    sed -i "s|uses: $repo@$tag\$|uses: $repo@$sha # $tag|" "$f"
    echo "$f: $repo@$tag -> ${sha:0:12}"
  done
done
