"""Keep the operator's answers word for word, and compare a plan with all of them.

Called by bin/answers.sh, which names the criteria that are not due yet.
File formats and rules: commands/_shared/owner-answers.md.

Exit 0: done, or the plan holds. 1: refused, each line names the next step. 2: a file cannot be read.
"""
import argparse, re, sys

from check import cmd_brief, cmd_check
from plans import Plan
from record import cmd_new, cmd_record
from texts import ID, Refused, Unreadable


def main(argv):
    parser = argparse.ArgumentParser(prog='answers.sh')
    parser.add_argument('command', choices=('record', 'new', 'check', 'brief'))
    parser.add_argument('plan')
    parser.add_argument('--said')
    parser.add_argument('--replaces')
    parser.add_argument('--phase', default='', choices=('', 'approve', 'close'))
    parser.add_argument('--judged', action='store_true')
    parser.add_argument('--briefs', action='store_true', help=argparse.SUPPRESS)
    parser.add_argument('--not-due', help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    if args.command != 'record' and (args.said or args.replaces):
        parser.error('--said and --replaces belong to `record`')
    if args.command != 'check' and args.judged:
        parser.error('--judged belongs to `check`')
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding='utf-8')
    try:
        plan = Plan(args.plan)
        if plan.key and (re.fullmatch(r'S\d+', plan.key) or not re.fullmatch(ID, plan.key)):
            raise Refused('`answers_key: %s` is no name for a plan; use a key such as R4' % plan.key)
        return {'record': cmd_record, 'new': cmd_new, 'check': cmd_check, 'brief': cmd_brief}[args.command](plan, args)
    except Refused as exc:
        for line in str(exc).split('\n'):
            print('REFUSED answers %s: %s' % (args.plan, line), file=sys.stderr)
        return 1
    except Unreadable as exc:
        print('answers: %s' % exc, file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
