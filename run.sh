#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ "${1:-}" == "ctl" ]]; then
    shift
    exec python3 "$SCRIPT_DIR/ctl.py" "$@"
fi
exec python3 "$SCRIPT_DIR/main.py" "$@"
