#!/usr/bin/env bash
# Full gate: analyzer, then tests. Stops at the first failure.
set -euo pipefail

cd "$(dirname "$0")/.."

flutter analyze
flutter test
