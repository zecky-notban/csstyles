#!/usr/bin/env bash
# Local quality gate: formatting, static analysis, and unit/widget tests.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Checking formatting"
dart format --output=none --set-exit-if-changed lib test

echo "==> Running analyzer"
flutter analyze

echo "==> Running tests"
flutter test

echo "All checks passed."
