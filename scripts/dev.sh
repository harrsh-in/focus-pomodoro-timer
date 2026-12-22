#!/usr/bin/env bash
# Runs the Flutter app with hot reload. The app is offline only, so no backend is started.
set -u

cd "$(dirname "$0")/.." && flutter run "$@"
