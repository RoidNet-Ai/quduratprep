#!/usr/bin/env bash
# The same gate CI runs, with pipefail on, so a deprecation or a failing test
# cannot slip through a pipe and surprise the pipeline. Run before every push.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter analyze
flutter test
echo "analyze and tests are clean"
