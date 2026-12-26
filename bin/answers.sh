#!/usr/bin/env bash
# answers.sh — keep the operator's answers word for word, and compare a plan with all of them.
#
# Usage:  bin/answers.sh record <plan> [--said "<his words>" [--replaces <id>]]   store what the operator said
#         bin/answers.sh new    <plan>                    record, name the file in the plan, list what to judge
#         bin/answers.sh check  <plan> [--phase close]    refuse a plan that skips or breaks an answer; the
#                                                         final reviewer adds --judged: "this is the text I read"
#         bin/answers.sh brief  <plan>                    write each session's answers into its brief
#
# Contract: commands/_shared/owner-answers.md. The words come from the transcript of the running session;
# ANSWERS_TRANSCRIPTS redirects its folder. `check` prints the lines the operator reads at approval.
#
# Exit: 0 done, or the plan holds · 1 refused · 2 a file or the transcript cannot be read, or bad usage
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=gate.sh
. "$root/bin/gate.sh"

sub=${1:-}; plan=${2:-}
case "$sub" in
    ''|-h|--help) sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; [ -n "$sub" ]; exit $? ;;
esac
{ [ -f "$plan" ] && [ -r "$plan" ]; } || die "cannot read plan: $plan"
shift 2

# A criterion with an open work item is not due, by the rule of `gate.sh verdict`.
src=$plan
if grep -q $'\r' "$plan"; then
    src=$(mktemp); trap 'rm -f "$src"' EXIT
    master_src "$plan" >"$src"
fi
not_due=$(covers_pairs "$src" | awk '$2 == "open" { print $1 }' | tr '\n' ' ' || true)
python3 -IB "$root/lib/answers" "$sub" "$plan" --not-due "$not_due" "$@"
