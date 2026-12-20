#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Golden screenshot tests: renders the showcase's scripted frames (hover,
# clicks, typing, scrolling, resize) and compares each, byte for byte, with
# the PNG in docs/screenshots.
#
#   scripts/test.sh [SHOWCASE_BINARY]
#
# The binary defaults to build/showcase, which scripts/build.sh writes. After
# an intended visual change, run `build/showcase docs/screenshots` to update
# the goldens and review the diff.

set -euo pipefail
cd "$(dirname "$0")/.."
"${1:-build/showcase}" --check docs/screenshots assets/inter.rpfont
