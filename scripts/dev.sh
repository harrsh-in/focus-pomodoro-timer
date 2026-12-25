#!/usr/bin/env bash
# Runs the Flutter app as a release build, because debug builds lag. Release has no hot reload.
# Pass --hot as the first argument for a debug build with hot reload.
# The app is offline only, so no backend is started.
set -u

mode=--release
if [ "${1:-}" = "--hot" ]; then
  mode=--debug
  shift
fi

cd "$(dirname "$0")/.." || exit

if [ -f dart_defines.json ]; then
  set -- --dart-define-from-file=dart_defines.json "$@"
else
  echo "dart_defines.json not found: build collects no usage data"
fi

# A run on a phone must work offline or without a PostHog login. A store build must not, so it fails there.
export HOG_NO_FAIL=1

flutter run "$mode" "$@"
