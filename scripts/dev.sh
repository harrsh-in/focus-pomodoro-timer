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
# PostHog keys, see .env.example.
[ -f .env ] && set -- --dart-define-from-file=.env "$@"
flutter run "$mode" "$@"
