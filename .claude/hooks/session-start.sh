#!/bin/bash
# Claude Code cloud sessions: install the
# tools shared with Codex.
set -euo pipefail

remote="${CLAUDE_CODE_REMOTE:-}"
[ "$remote" = true ] || exit 0
cd "$CLAUDE_PROJECT_DIR"

# The shared scripts (an app's .ci) and the
# checkers.
bash .github/setup-ci.sh
venv="$HOME/.cache/app-venv"
echo "export PATH=\"$venv/bin:\$PATH\"" \
  >> "$CLAUDE_ENV_FILE"
