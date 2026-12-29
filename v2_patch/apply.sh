#!/usr/bin/env bash
# Copy the V2 files over V1. Run from the repository root on feature/print-mode-v2.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
branch="$(git rev-parse --abbrev-ref HEAD)"
[ "$branch" != "main" ] || { echo "Refusing to apply V2 directly on main" >&2; exit 1; }
cp v2_patch/site/. -r site/
cp v2_patch/tests/logic.test.js tests/logic.test.js
echo "V2 applied. Run: node --test tests/logic.test.js"
