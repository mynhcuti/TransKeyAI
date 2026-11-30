#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="${SCRIPT_DIR}/../ios"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Error: xcodegen is not installed. Install it on macOS with: brew install xcodegen" >&2
  exit 1
fi

cd "$IOS_DIR"
xcodegen generate
echo "Generated ${IOS_DIR}/TransKeyAI.xcodeproj successfully."
