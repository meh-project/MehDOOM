#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
exec bash tools/check-platform-reference.sh c_ceiling_reference.c ceiling_reference_test.meh
