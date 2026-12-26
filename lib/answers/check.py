"""Compare a plan with every answer, and write each session's answers into its brief."""
import os, re

from plans import CLOSED, MIN_WORDS, VERDICTS, Row, hits, holds, only_ids, overlap, table
from store import Record
from texts import ID, Refused, comma, norm, note, read, short, write

NOT_EVIDENCE = {'## Open questions', '## Open & deferred', '## Answers'}


class Check:
    def __init__(self, plan, phase, not_due):
        self.plan, self.phase, self.not_due = plan, phase, not_due
        self.bad, self.out, self.unfinished = [], [], {}
        self.carriers = (plan.master or plan).carriers
        self.record = Record(plan.files)
        self.debts = plan.debts(self.record)
        self.quotable = [l for l in plan.lines() if l.section not in NOT_EVIDENCE and not l.text.startswith('#')]
        self.cited = {}
        for row, line in table(plan.text, '## Success criteria')[1]:
            for id in comma(row.get('answers', '')):
                self.cited.setdefault(id, []).append((row, line))
        self.rows = plan.verdicts.rows
        self.bad += plan.verdicts.bad
        if self.rows and 'session' not in plan.verdicts.head:
            self.bad.append('the first line of %s is gone; run `bin/answers.sh new %s`' % (plan.verdict_path, plan.path))
        self.master_rows = {}
        if plan.master and plan.master.files:
            theirs = Record(plan.master.files)
            for row in (r for r in plan.master.verdicts.rows.values() if r.verdict):
                self.master_rows[self.record.find(theirs.all[row.id].idents) if row.id in theirs.all else row.id] = row
        self.strict = plan.proposed or phase == 'approve'
        self.judged = [i for i in self.record.live if i in self.debts or i not in self.master_rows]

    def sessions(self):
        return self.plan.sessions or (self.plan.master.sessions if self.plan.master else {})

    def session_defect(self, sid):
        row = self.sessions()[sid]
        if row.get('status') == 'dropped':
            return 'names session %s, which is dropped; %s' % (sid, self.open_sessions())
        if row.get('command') == '/v-do':
            return 'names session %s, whose /v-do writes no plan; give it /v-work, or %s' % (sid, self.open_sessions())
        if row.get('status') == 'done' and self.strict:
            return 'names session %s, which is done; use `builds` when this plan builds all the words handed to it, or %s' % (
                sid, self.open_sessions())
        return None

    def open_sessions(self):
        ids = [i for i, r in self.sessions().items() if r.get('status') in ('todo', 'doing') and r.get('command') != '/v-do']
        return 'name an open session (%s), or add one' % (', '.join(ids) or 'none is open')

    def check_quote(self, row):
        if not row.line:
            yield 'quotes no plan line; copy the line of the plan that decides it'
        elif only_ids(row.line, {key for key, _ in self.plan.files}):
            yield 'quotes a line that holds only ids; quote the line that builds the answer'
        elif not any(hits(row.line, l) for l in self.quotable):
            yield ('quotes a line that the plan, its briefs and its requirements do not hold: "%s" '
                   '(a whole line, or %d words in a row)' % (short(row.line, 80), MIN_WORDS))

    def check_words(self, row, answer):
        if not row.words:
            yield 'names no words of the answer; copy the words that are left out or contradicted'
        elif not holds(row.words, answer.words):
            yield 'names words that the answer does not hold: "%s"; copy them letter for letter' % short(row.words, 80)

    def check_builders(self, row):
        if not self.plan.sessions:
            if row.builders != ['this']:
                yield 'needs the builder `this`'
            return
        if not row.builders:
            yield 'names no builder; ' + self.open_sessions()
        for sid in row.builders:
            if sid not in self.plan.sessions:
                yield 'names the builder %s, which is no session of this plan; %s' % (sid, self.open_sessions())
            elif self.session_defect(sid):
                yield self.session_defect(sid)

    def check_receivers(self, row):
        if not row.receivers:
            yield ('names nobody who builds %s; write a session id, or the `answers_key` of a plan, such as R4'
                   % ('the rest' if row.verdict == 'part' else 'it'))
        for name in row.receivers:
            if name in ('this', self.plan.key, self.plan.sid) or name in row.builders:
                yield 'hands work to its own builder; use `builds`, or name another session or plan'
                continue
            defect = None
            if name in self.sessions():
                defect = self.session_defect(name)
            elif re.fullmatch(r'S\d+', name) or not re.fullmatch(ID, name):
                defect = ('names the receiver %s, which is no session here; write a session id, or the `answers_key` of a '
                          'plan, such as R4' % name)
            elif self.strict and CLOSED.issuperset(self.carriers.get(name, ['proposed'])):
                defect = 'is handed to plan %s, which is %s; hand it to an open plan, or build it here' % (
                    name, self.carriers[name][0])
            if not defect and self.plan.master and self.plan.master.files and name not in self.handed_by_master(row.id):
                defect = ('hands work to %s, and %s does not say so: add the row there, then run `bin/answers.sh brief %s`'
                          % (name, self.plan.master.verdict_path, self.plan.master.path))
            if defect:
                yield defect

    def handed_by_master(self, id):
        row = self.master_rows.get(id)
        return set(row.builders) | set(row.receivers) if row else set()

    def check_debt(self, row, debt):
        if row.verdict in ('later', 'kept'):
            yield 'is handed to this plan by %s, so it needs `builds` or `part`' % debt.source
        if row.verdict != 'part' or all(name in self.plan.sessions for name in row.receivers):
            return
        spared = any(set(row.receivers) <= who and holds(row.words.casefold(), norm(words).casefold()) for words, who in debt.spared)
        if not spared and (debt.handed is None or any(overlap(row.words, w) for w in debt.handed)):
            yield ('hands on words that %s gave to this plan; build them, split that row between open sessions, or ask the '
                   'operator' % debt.source)

    def check_criterion(self, row):
        cited = self.cited.get(row.id, [])
        if not cited:
            yield 'is cited by no success criterion; name it in the `answers` column, which stands before `verdict`'
            return
        if row.verdict != 'breaks' and not any(hits(row.line, line) for _, line in cited):
            yield 'must quote the success criterion that cites it (%s)' % cited[0][0].get('id', '')
        if self.phase == 'close':
            for crit, _ in cited:
                if crit.get('verdict') != 'MET' and crit.get('id') in self.not_due:
                    self.unfinished[row.id] = crit.get('id')
                    if self.plan.master:
                        yield ('is not built: the work of its criterion %s is still open; finish it before this session '
                               'closes' % crit.get('id'))
                elif crit.get('verdict') != 'MET':
                    yield ('is not built: its criterion %s is not MET; build it, then run `bin/gate.sh verdict %s --run`'
                           % (crit.get('id'), self.plan.path))

    def defects(self, row, answer):
        debt, builds = self.debts.get(row.id), row.verdict in ('builds', 'part')
        if row.verdict not in VERDICTS:
            yield 'has the verdict "%s"; use %s' % (row.verdict, ', '.join(VERDICTS))
            return
        if row.receivers and row.verdict in ('builds', 'kept'):
            yield 'has the verdict `%s` and the receiver %s; use `part` or `later`, or empty the cell' % (
                row.verdict, ', '.join(row.receivers))
        if row.disputed is not None and row.verdict in ('builds', 'kept'):
            yield 'has the verdict `%s` and is disputed; only `breaks` can be, so correct one of the two cells' % row.verdict
        if debt:
            yield from self.check_debt(row, debt)
        if builds:
            yield from self.check_builders(row)
        if builds or row.verdict == 'breaks':
            yield from self.check_quote(row)
        if row.verdict in ('part', 'breaks'):
            yield from self.check_words(row, answer)
        if row.verdict in ('part', 'later'):
            yield from self.check_receivers(row)
        if row.verdict == 'breaks':
            if row.disputed == '':
                yield 'is disputed without a reason; write `disputed: <reason>`'
            elif row.line and row.disputed is None:
                yield ('is broken by "%s"; change the plan, or ask the operator with the change question of '
                       'commands/_shared/owner-answers.md' % short(row.line, 120))
        if not self.plan.sessions and (builds or (debt and self.phase == 'close')):
            yield from self.check_criterion(row)
        if row.verdict in ('later', 'kept') and row.id in self.cited:
            yield ('has the verdict `%s`, and the criterion %s cites it; judge it as built, or take the id out of the '
                   'criterion' % (row.verdict, self.cited[row.id][0][0].get('id', '')))

    def run(self):
        missing = []
        for id in sorted(self.rows):
            if id not in self.record.all:
                self.bad.append('%s stands in %s and in no answers file; correct the id, delete the row, or add its file to '
                                'the `answers` key' % (id, self.plan.verdict_path))
        for id in self.record.live:
            row = self.rows.get(id, Row(id))
            if row.verdict:
                self.bad += ['%s %s' % (id, d) for d in self.defects(row, self.record.all[id])]
            elif id in self.judged:
                missing.append(id)
        # After approval a new answer stops nothing, unless it replaces one this plan builds, or a criterion cites it.
        built = {now for i, r in self.rows.items() if r.verdict in ('builds', 'part') and i in self.record.all
                 for now in self.record.current(i)}
        late = [i for i in missing if not self.strict and i not in self.debts and i not in built and i not in self.cited]
        if self.phase == 'close':
            # What he said in this session, or in the plan's own file, is about this work. A plan compared with nothing
            # never closes.
            compared, own = self.plan.master or any(r.verdict for r in self.rows.values()), os.path.realpath(self.plan.beside())
            late = [i for i in late if compared and not self.said_now(i) and (
                self.plan.sessions or own not in {path for path, _ in self.record.all[i].idents})]
        needed = [i for i in missing if i not in late]
        if needed:
            self.bad.append('%d answer(s) without a verdict: %s. Run `bin/answers.sh new %s`, then the final reviewer'
                            % (len(needed), ', '.join(needed), self.plan.path))
        self.report(late)
        return self.bad

    def about(self, id):
        a = self.record.all[id]
        return 'You said "%s" (%s, about: %s).' % (short(a.reply, 200), id, short(a.question, 160))

    def who(self, name):
        """A receiver, with a note when no plan carries that name yet."""
        return name if name in self.sessions() or name in self.carriers else name + ' (no plan yet)'

    def said_now(self, id):
        """The answer was given in the session that ran `new` last."""
        asked = self.plan.verdicts.head.get('session')
        return bool(asked) and self.record.all[id].session == asked

    def report(self, late):
        rows = [self.rows[i] for i in self.record.live if i in self.rows and self.rows[i].verdict]
        count = lambda v: len([r for r in rows if r.verdict == v])
        lines = ['answers: %d checked, %d built here, %d partly, %d later, %d not affected, %d disputed'
                 % tuple([len(rows)] + [count(v) for v in VERDICTS])]
        counted = {}
        for row in rows:
            who = ', '.join(map(self.who, row.receivers))
            if row.verdict == 'part':
                lines.append('- %s This plan leaves out "%s"; %s builds it.' % (self.about(row.id), short(row.words, 200), who))
            elif row.verdict == 'breaks':
                lines.append('- %s The reviewer says this breaks it: "%s". The author disagrees: %s' % (
                    self.about(row.id), short(row.line, 200), row.disputed))
            elif row.verdict in ('kept', 'later') and self.said_now(row.id):
                what = '%s builds it.' % who if who else 'Nothing in this plan touches it.'
                lines.append('- %s This plan does not build it. %s' % (self.about(row.id), what))
            else:
                for name in row.receivers:
                    counted[name] = counted.get(name, 0) + 1
        for old, new in [(old, new) for old, news in self.record.next.items() for new in news]:
            # Once a replacement is shown and approved, later plans stay silent about it. A table proves no dialog.
            if self.said_now(new) or old in self.rows or not self.record.all[new].session:
                lines.append('- You changed %s to %s: before "%s", now "%s".' % (
                    old, new, short(self.record.all[old].reply, 200), short(self.record.all[new].reply, 200)))
        lines += ['- %s builds %d other answer%s of yours.' % (self.who(n), c, 's' * (c > 1)) for n, c in counted.items()]
        for id, criterion in self.unfinished.items():
            lines.append('- %s It is not built yet: the work of its criterion %s is still open.' % (self.about(id), criterion))
        if late:
            lines.append('- Not compared with this plan yet: %s.' % ', '.join(late))
        if self.rows and self.plan.verdicts.head.get('text') != self.plan.text_hash():
            lines.append('- The plan text is not the one the reviewer compared with your answers.')
        self.out = lines


def cmd_check(plan, args):
    for one in filter(None, (plan.master, plan)):
        if one.unset():
            raise Refused('the `answers` key of %s is empty; run `bin/answers.sh new %s`' % (one.path, plan.path))
        if one.unlisted:
            raise Refused('the `answers` key of %s leaves out %s; run `bin/answers.sh new %s`' % (
                one.path, ', '.join(path for _, path in one.unlisted), plan.path))
    if not plan.files:
        if plan.proposed:
            print('answers: no answers on file')
        return 0
    check = Check(plan, args.phase, set((args.not_due or '').split()))
    if args.judged:
        plan.verdicts.save(text=plan.text_hash())
    bad = check.run()
    if args.briefs and plan.sessions and not bad:
        changed, bad = briefs(plan, check.record)
        bad += ['the answers in %s are missing or out of date; run `bin/answers.sh brief %s`' % (path, plan.path)
                for path in changed]
    if bad:
        raise Refused('\n'.join(bad))
    print('\n'.join(check.out))
    return 0


START = '## Answers'
INTRO = ("<!-- Written by `bin/answers.sh brief`. The operator's exact words: build them, and name each id in the\n"
         '     `answers` cell of a success criterion of the session plan. -->')


def block(record, tasks):
    out = [START, INTRO, '']
    for id, what in tasks:
        a = record.all[id]
        out += ['### ' + id, '- build: ' + what] + (['- said: ' + a.said] if a.said else []) + [''] + a.body + ['']
    return '\n'.join(out)


def tasks(plan, record):
    """What each session of the plan builds: {session: {id: which part}}."""
    out = {}
    for row, id in plan.verdicts.in_force(record):
        if row.id not in record.all or row.verdict not in ('builds', 'part', 'later'):
            continue
        part = row.verdict == 'part' and id == row.id
        rest = 'everything except "%s", which %s builds' % (row.words, ', '.join(row.receivers)) if part else 'all of it'
        for sid in row.builders if row.verdict != 'later' else []:
            out.setdefault(sid, {})[id] = rest
        for sid in row.receivers if row.verdict != 'builds' else []:
            out.setdefault(sid, {})[id] = '"%s"' % row.words if part else 'all of it'
    return out


def briefs(plan, record):
    """The new text of every brief whose answers block is out of date, by path, and the sessions without a brief."""
    owed, changed, bad = tasks(plan, record), {}, []
    for sid in plan.sessions if plan.briefs() else []:
        path = next(iter(plan.briefs(sid)), None)
        if not path:
            bad += ['session %s has answers to build and no brief; write %s/briefs/%s-<slug>.md from templates/handoff.md, '
                    'then run `bin/answers.sh brief %s`' % (sid, plan.folder, sid, plan.path)] if sid in owed else []
            continue
        old = read(path)
        want = block(record, sorted(owed[sid].items())) if sid in owed else ''
        have = re.search(r'^## Answers[ \t]*\n.*?(?=^## |\Z)', old, re.M | re.S)
        before, after = (old[:have.start()], old[have.end():]) if have else (old.rstrip('\n') + '\n\n', '')
        new = before + want + ('\n' if want and after else '') + after if have or want else old
        if new != old:
            changed[path] = new
    return changed, bad


def cmd_brief(plan, args):
    if not plan.files:
        print('answers: no answers on file')
        return 0
    if not os.path.exists(plan.verdict_path):
        raise Refused('no verdict file; run `bin/answers.sh new %s`, then the final reviewer' % plan.path)
    plan.verdicts.whole()
    if not plan.briefs():
        note('this plan has no briefs, so each session reads the verdict file')
    changed, bad = briefs(plan, Record(plan.files))
    for path, text in changed.items():
        write(path, text)
    if bad:
        raise Refused('\n'.join(bad))
    return 0
