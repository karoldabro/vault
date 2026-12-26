"""A plan, its verdict file, and what other plans hand to it."""
import functools, glob, hashlib, os, pathlib, re
from dataclasses import dataclass, field

from store import Record
from texts import Refused, Unreadable, cells, comma, front, is_row, is_rule, norm, note, peek, read, split_front, write

LIVE_COLUMNS = {'status', 'verdict', 'evidence', 'date', 'state', 'disposition', 'deviation'}
LIVE_ROWS = {'baseline', 'last run'}            # `gate.sh goal` writes these rows
CLOSED = {'executed', 'superseded', 'failed'}
MIN_WORDS = 8
VERDICTS = ('builds', 'part', 'later', 'kept', 'breaks')


@dataclass
class Row:
    id: str
    verdict: str = ''
    line: str = ''
    words: str = ''
    builders: list = field(default_factory=list)
    receivers: list = field(default_factory=list)
    disputed: str = None


@dataclass
class Debt:
    source: str
    handed: list = None         # the words handed over; None means the whole answer
    spared: list = field(default_factory=list)      # (words, receivers) the master took out of the whole answer


@dataclass
class Line:
    section: str
    text: str
    kept: str                   # the text without the cells a running plan changes by itself
    cells: list = None
    live: set = None


def table_lines(text):
    """The lines of a document that a verdict may quote or a hash may cover."""
    text = re.sub(r'<!--.*?-->', '', split_front(text)[1], flags=re.S)
    out, section, header, lines = [], '', None, text.split('\n')
    for n, line in enumerate(lines):
        if line.startswith('## '):
            section = line.rstrip()
        if not is_row(line):
            header = None
            if norm(line):
                out.append(Line(section, line, norm(line)))
            continue
        if is_rule(line):
            continue
        row = cells(line)
        if header is None:
            header = row if n + 1 < len(lines) and is_rule(lines[n + 1]) else []
        live = {i for i, h in enumerate(header) if h.lower() in LIVE_COLUMNS}
        if row[0].lower() not in LIVE_ROWS:
            out.append(Line(section, line, norm(' | '.join(c for i, c in enumerate(row) if i not in live)), row, live))
    return out


def table(text, heading):
    """The rows under a heading as dictionaries, each with its Line."""
    rows = [l for l in table_lines(text) if l.section == heading and l.cells is not None]
    names = [h.lower() for h in rows[0].cells] if rows else []
    return names, [(dict(zip(names, l.cells)), l) for l in rows[1:] if any(l.cells)]


def forms(text):
    """A quote as written, and without the marks a reviewer may put around it."""
    text = norm(text)
    return [text, norm(text[1:-1])] if len(text) > 2 and text[0] + text[-1] in ('""', '“”', '``') else [text]


def hits(quote, line):
    """The quote is the whole line, or at least MIN_WORDS words in a row of it."""
    for text in forms(quote):
        if line.cells is not None:
            row = cells(text) if is_row(text) else []
            if len(row) == len(line.cells) and all(row[i] == c for i, c in enumerate(line.cells) if i not in line.live):
                return True
            text = norm(text.replace('\\|', '|').strip('| '))
        if text == line.kept or (len(text.split()) >= MIN_WORDS and inside(text, line.kept)):
            return True
    return False


def only_ids(quote, keys):
    return not [t for t in re.findall(r'[^\s,;:()|`*\[\]]+', quote)
                if t not in keys and re.search(r'[^\W\d_]{2}', t) and not re.search(r'\d', t)]


def pieces(form):
    """`…` joins pieces that stand apart."""
    return [p for p in re.split(r'\s*\[?(?:…|\.\.\.)\]?\s*', form) if p]


def inside(piece, text):
    return bool(re.search(r'(?<!\w)%s(?!\w)' % re.escape(piece), text))


def holds(words, text):
    """The text has the words, as whole words and letter for letter."""
    return any(pieces(form) and all(inside(p, text) for p in pieces(form)) for form in forms(words.replace('\\|', '|')))


def runs(text):
    """Every four words in a row."""
    words = re.findall(r'\w+', text)
    return {tuple(words[i:i + 4]) for i in range(len(words) - 3)}


def overlap(a, b):
    """One text has a piece of the other, or they share four words in a row."""
    a, b = norm(a).casefold(), norm(b).casefold()
    return bool(runs(a) & runs(b)) or any(inside(x, y) or inside(y, x) for x in pieces(a) for y in pieces(b))


class Verdicts:
    """A verdict file: the values of its first line, its rows by id, and what is wrong with its form."""

    def __init__(self, path):
        self.path, self.head, self.lines, self.rows, self.bad = path, {}, [], {}, []
        for n, line in enumerate(read(path).split('\n') if os.path.exists(path) else [], 1):
            if line.startswith('#'):
                self.head = self.head or dict(zip(line[1:].split()[::2], line[1:].split()[1::2]))
            elif line.strip():
                self.lines.append(line)
                self.parse(n, line)

    def parse(self, n, line):
        part = [c.strip() for c in line.split('\t')]
        if len(part) > 6:
            self.bad.append('line %d of %s has %d columns instead of 6; separate six cells by tabs' % (n, self.path, len(part)))
            return
        id, verdict, quote, words, builder, receiver = ['' if c == '-' else c for c in part] + [''] * (6 - len(part))
        row = Row(norm(id), verdict.lower(), quote, words, comma(builder), comma(receiver))
        if receiver.lower().startswith('disputed'):
            row.disputed, row.receivers = receiver.partition(':')[2].strip(), []
        if row.id in self.rows:
            self.bad.append('%s has two rows in %s; keep one' % (row.id, self.path))
        self.rows[row.id] = row

    def in_force(self, record):
        """The rows that still assign work, each with the current answer it assigns: the row of a replaced answer counts
        for the new one until that has a row of its own."""
        judged = {id for id, row in self.rows.items() if row.verdict}
        for row in self.rows.values():
            for id in record.heirs(row.id, judged):
                yield row, id

    def whole(self):
        """Refuse a file with a row that nobody can read, because it may be the row that hands work over."""
        bad = self.bad + ['%s has the verdict "%s" in %s; use %s' % (row.id, row.verdict, self.path, ', '.join(VERDICTS))
                          for row in self.rows.values() if row.verdict and row.verdict not in VERDICTS]
        if bad:
            raise Refused('\n'.join(bad))

    def save(self, **head):
        """Write the file back with new values in its first line; the reviewer's rows stay as they are."""
        self.head = {'session': '-', 'text': '-', **self.head, **head}
        write(self.path, '# session %(session)s text %(text)s\n' % self.head + '\n'.join(self.lines) + '\n')


def ancestors(folder):
    """The folder and every folder above it."""
    return [folder] + [str(p) for p in pathlib.Path(folder).parents]


class Plan:
    def __init__(self, path, session=True):
        self.path, self.text = os.path.realpath(path), read(path)
        self.folder, name = os.path.split(self.path)
        self.stem = name[:-3] if name.endswith('.md') else name
        self.name = re.sub(r'[^\w.-]', '-', os.path.basename(self.folder) if self.stem == 'plan' else self.stem)
        self.status = (front(self.text, 'status') or 'proposed').lower()
        self.key = front(self.text, 'answers_key') or ''
        self.parent, _, self.sid = (front(self.text, 'session_of') or '').rpartition('#') if session else ('', '', '')
        names, rows = table(self.text, '## Sessions')
        self.sessions = {r['id']: r for r, _ in rows if r.get('id')} if 'id' in names and 'status' in names else {}
        self.verdict_path = os.path.join(self.folder, self.stem + '.answers.tsv')
        self.setting = front(self.text, 'answers')
        open_list = (self.setting or '').startswith('[') and not self.setting.endswith(']')
        if open_list or re.search(r'^answers:.*\n(?:[ \t]*(?:#.*)?\n)*(?:[ \t]+[^\s#]|- |\[|\])', split_front(self.text)[0], re.M):
            raise Unreadable('%s: write the `answers` key on one line, as `answers: [<path>, <KEY>=<path>]`' % self.path)

    @functools.cached_property
    def master(self):
        if not self.parent and not self.sid:
            return None
        path = os.path.join(self.folder, os.path.expanduser(self.parent))
        if not self.parent or not os.path.isfile(path):
            raise Unreadable('`session_of` of %s names no readable master plan: %s' % (self.path, self.parent or self.sid))
        return Plan(path, session=False)

    @functools.cached_property
    def files(self):
        """The answers files of this plan, then those of its master."""
        own = self.listed()
        listed = {os.path.realpath(path) for _, path in own}
        return own + [f for f in (self.master.files if self.master else []) if os.path.realpath(f[1]) not in listed]

    @functools.cached_property
    def verdicts(self):
        return Verdicts(self.verdict_path)

    def listed(self):
        value = re.sub(r'^\[|\]$', '', self.setting or '').strip()
        if value.lower() == 'none':
            return []
        out = []
        for item in comma(value):
            key, eq, path = item.strip('"\'').partition('=')
            key, path = (key.strip(), path.strip()) if eq else ('', key)
            path = os.path.expanduser(path)
            out.append((key, os.path.normpath(path if os.path.isabs(path) else os.path.join(self.folder, path))))
        return out

    @property
    def proposed(self):
        """An unknown status counts as proposed, so a typo never loosens the check."""
        return self.status != 'approved' and self.status not in CLOSED

    def beside(self):
        """The answers file next to the plan: where `record` writes when no key names another."""
        return os.path.join(self.folder, 'answers.md' if self.stem == 'plan' else self.stem + '.answers.md')

    def unset(self):
        return self.setting is not None and not self.listed() and 'none' not in self.setting.lower()

    def briefs(self, sid='*'):
        return sorted(glob.glob(os.path.join(glob.escape(self.folder), 'briefs', '%s-*.md' % sid)))

    def documents(self):
        """The plan, its briefs and its requirements: every text a verdict may quote."""
        feature = self.stem == 'plan'
        name = os.path.basename(self.folder) if feature else self.stem
        near = [os.path.join(self.folder, 'requirements.md')] if feature else []
        near += [os.path.join(up, 'requirements', name + '.md') for up in ancestors(self.folder)]
        return [self.path] + (self.briefs() if self.sessions else []) + [p for p in near if os.path.isfile(p)][:1]

    def lines(self):
        return [l for p in self.documents() for l in table_lines(read(p))]

    def text_hash(self):
        kept = '\n'.join(l.kept for l in self.lines() if l.section != '## Answers')
        return hashlib.sha256(kept.encode()).hexdigest()[:16]

    def shelf(self):
        """The nearest `plans` or `_features` folder above the plan."""
        return next((up for up in ancestors(self.folder) if os.path.basename(up) in ('plans', '_features')), None)

    def neighbours(self, pattern):
        return sorted(glob.glob(os.path.join(glob.escape(self.shelf()), '**', pattern), recursive=True)) if self.shelf() else []

    @functools.cached_property
    def carriers(self):
        """The statuses of the other plans, by the answers_key they carry."""
        out = {}
        for path in self.neighbours('*.md'):
            text = peek(path) if os.path.realpath(path) != self.path else ''
            if front(text, 'answers_key'):
                out.setdefault(front(text, 'answers_key'), []).append((front(text, 'status') or 'proposed').lower())
        return out

    def givers(self):
        """The plans that may hand answers to this one, each with the name it uses for this plan."""
        if self.master and self.master.files:
            if not os.path.exists(self.master.verdict_path):
                raise Unreadable('the master plan %s has no verdict file; run `bin/answers.sh new %s`' % (self.master.path, self.path))
            yield self.master, self.sid
        for path in self.neighbours('*.answers.tsv') if self.key else []:
            plan = path[:-len('.answers.tsv')] + '.md'
            if os.path.isfile(plan) and os.path.realpath(plan) != self.path and any(
                    self.key in row.receivers for row in Verdicts(path).rows.values()):
                giver = Plan(plan)
                if giver.status not in ('superseded', 'failed'):
                    yield giver, self.key

    def handed(self):
        """Every row that hands this plan an answer: (giver, I am its builder, row, the idents of the current answer, the
        answer changed after the row)."""
        for plan, me in self.givers():
            row_names_me = lambda row: (me in row.receivers and row.verdict in ('part', 'later')) or (
                plan is self.master and me in row.builders and row.verdict in ('builds', 'part'))
            if plan is self.master:
                plan.verdicts.whole()
            if not any(map(row_names_me, plan.verdicts.rows.values())):
                continue
            theirs = Record(plan.files)
            for row, id in plan.verdicts.in_force(theirs):
                if not row_names_me(row):
                    continue
                if row.id not in theirs.all:
                    raise Refused('%s hands %s to this plan, and no answers file of that plan holds the id; correct %s'
                                  % (plan.path, row.id, plan.verdict_path))
                yield plan, me in row.builders, row, theirs.all[id].idents, id != row.id

    def debts(self, record):
        """Every answer another plan hands to this one, by its current id."""
        out = {}
        for plan, builds, row, idents, changed in self.handed():
            mine = record.find(idents)
            if not mine:
                raise Refused('%s hands %s to this plan; run `bin/answers.sh new %s`, which adds its answers file to the '
                              '`answers` key' % (plan.path, row.id, self.path))
            whole = builds or changed or row.verdict == 'later' or record.current(mine) != [mine]
            for id in record.current(mine):
                debt = out.setdefault(id, Debt(plan.path, []))
                debt.handed = None if whole or debt.handed is None else debt.handed + [row.words]
                debt.spared += [(row.words, set(row.receivers))] if builds and row.verdict == 'part' else []
        return out

    @functools.cached_property
    def unlisted(self):
        """The files this plan must read and does not list: its own, those that hold a handed answer, and those that
        change an answer it reads."""
        listed, keys, out = {os.path.realpath(p) for _, p in self.files}, {k for k, _ in self.files}, []

        def add(key, path, optional=False):
            if os.path.realpath(path) in listed:
                return
            free, n = key, 2
            while free in keys:
                free, n = '%s-%d' % (key, n), n + 1
            if optional:        # a broken file of another plan never blocks this one, and never goes by in silence
                try:
                    if not Record(self.files + out + [(free, path)]).changed_by(os.path.realpath(path)):
                        return
                except Unreadable as exc:
                    return note('%s may change an answer this plan reads, and is left out until it can be read: %s' % (path, exc))
            keys.add(free)
            listed.add(os.path.realpath(path))
            out.append((free, path))

        if front(peek(self.beside()), 'type') == 'answers':
            add((self.key or self.name) if self.files else '', self.beside())
        for plan, _, _, idents, _ in self.handed():
            for key, path in plan.files:
                if os.path.realpath(path) in {p for p, _ in idents}:
                    add(key or plan.key or plan.name, path)
        for path in (self.master or self).neighbours('*.md'):
            if any(os.path.basename(one) + '#' in answers_text(path) for one in listed):
                name = os.path.basename(path)[:-3]
                name = re.sub(r'\.?answers$', '', name) or os.path.basename(os.path.dirname(path))
                add(re.sub(r'[^\w.-]', '-', name), path, optional=True)
        return out


@functools.lru_cache(maxsize=None)
def answers_text(path):
    """The text of an answers file, also with a broken byte, so that its reader can name what is wrong."""
    try:
        text = read(path, errors='replace')
    except Unreadable as exc:
        return (path.endswith('answers.md') and note('%s, so its changes are left out' % exc)) or ''
    return text if path.endswith('answers.md') or front(text, 'type') == 'answers' else ''
