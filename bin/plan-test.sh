#!/usr/bin/env bash
# plan-test.sh — the scripts /v-plan-test runs: fill prompt templates, check that owner answers reached
# the plan, count table rows, estimate remaining defects, build the review page.
#
# Usage: bin/plan-test.sh render|precheck|count|estimate|page <args>   (lib/plan-test.py lists them)
# Exit:  0 ok · 1 the check found something · 2 usage error or unreadable input
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 -I "${here}/../lib/plan-test.py" "$@"
