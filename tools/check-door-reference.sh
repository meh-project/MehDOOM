#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
exec bash tools/check-platform-reference.sh c_door_reference.c door_reference_test.meh
