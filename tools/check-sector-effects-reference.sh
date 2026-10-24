#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
exec bash tools/check-damage-reference.sh c_sector_effects_reference.c sector_effects_test.meh
