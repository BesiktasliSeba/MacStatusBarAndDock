#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# run-suite.sh: the Mac tests, picked and run in one go (tools/run-suite.py says how).
#   tools/run-suite.sh --changed <base> [--asan] [-j N]     the tests a change touches
#   tools/run-suite.sh --pure-c --asan                      every C suite under AddressSanitizer + UndefinedBehaviorSanitizer
#   tools/run-suite.sh --all [--tier fast]                  everything (fast: without the Mac Catalyst tests)
#   tools/run-suite.sh test-foo test-bar                    those tests
#   tools/run-suite.sh ... --list                           only say which tests
# Mac only; it builds and runs the tests in this tree and nothing else.
exec python3 -I "$(cd "$(dirname "$0")" && pwd)/run-suite.py" "$@"
