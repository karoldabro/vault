#!/usr/bin/env bash
# render-master.sh — write the operator page of one /v-pm master plan.
#
# Usage:  bin/render-master.sh <plan> [--stdout]
#         bin/render-master.sh <plan> --kind
#         bin/render-master.sh <plan> --record <https://claude.ai/artifact/<id> | file:<page name>>
#
# Writes <plan name>.human.html beside the plan, or prints the same bytes with --stdout. --kind prints
# the page any plan gets: master, human or none. --record writes human_plan and the .gitattributes line
# the publish routine needs. Contract: commands/_shared/master-page.md.
#
# Exit: 0 done, 2 the plan cannot be rendered or recorded; the cases are in the contract.

set -euo pipefail
export LC_ALL=C

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=gate.sh
. "$ROOT/bin/gate.sh"
# shellcheck source=../lib/human-render.sh
. "$ROOT/lib/human-render.sh"
# shellcheck source=../lib/master-render.sh
. "$ROOT/lib/master-render.sh"

plan="" to_stdout=0 mode=render record=""
while [ $# -gt 0 ]; do
    case "$1" in
        --stdout) to_stdout=1; shift ;;
        --kind)   mode=kind; shift ;;
        --record) mode=record; record=${2:-}; [ -n "$record" ] || die "--record needs a value"; shift 2 ;;
        -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*)       die "unknown option: $1" ;;
        *)        [ -z "$plan" ] || die "render-master takes one plan"; plan=$1; shift ;;
    esac
done
[ -n "$plan" ] || die "no plan given"
{ [ -f "$plan" ] && [ -r "$plan" ]; } || die "cannot read: $plan"

case "$mode" in
    kind)   src=$(mktemp); trap 'rm -f "$src"' EXIT; tr -d '\r' < "$plan" > "$src"; master_page_kind "$plan" "$src" ;;
    record) master_record "$plan" "$record" ;;
    *)      master_render "$plan" "$to_stdout" ;;
esac
