#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=link-entries.sh
source "$SCRIPT_DIR/link-entries.sh"

link_targets=()
for entry in "${link_entries[@]}"; do
  link_targets+=("${entry#*|}")
done

for target in "${link_targets[@]}"; do
  if [[ ! -L "$target" ]]; then
    echo "skip non-symlink: '$target'"
    continue
  fi

  if unlink "$target" 2> /dev/null; then
    echo "unlink '$target'"
  else
    echo "unlink: '$target' not found"
  fi
done
