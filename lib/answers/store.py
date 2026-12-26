"""The answers files: every answer the operator gave, word for word."""
import os, re
from dataclasses import dataclass, field

from texts import ID, Unreadable, cells, comma, is_row, is_rule, norm, read, short


@dataclass
class Answer:
    id: str
    question: str
    reply: str
    words: str
    body: list
    idents: set
    said: str = ''
    session: str = ''
    replaces: list = field(default_factory=list)


FIELDS = ('Question', 'Answer', 'Meaning', 'Notes')


def quoted(name, text):
    first, *rest = text.replace('\r\n', '\n').split('\n')
    return ['> %s: %s' % (name, first)] + ['>   ' + line for line in rest]


def unquoted(lines):
    out, name = {}, None
    for line in lines:
        m = re.match(r'> (%s): ?(.*)$' % '|'.join(FIELDS), line, re.S)
        if m:
            name, out[m[1]] = m[1], [m[2]]
        elif name:
            out[name].append(line[4:])
    return {k: '\n'.join(v) for k, v in out.items()}


def pick(header, row, pattern, default):
    found = [c for h, c in zip(header[1:], row[1:]) if c and re.search(pattern, h, re.I)]
    return found or [default]


def parse_entry(lines, i, lost):
    """The entry whose fields start at line i, and the line after it."""
    meta, body, start = {}, [], i
    while i < len(lines) and not re.match(r'#+ ', lines[i]) and not is_row(lines[i]):
        m = re.match(r'- (\w+): (.*)$', lines[i])
        if m:
            meta[m[1]] = m[2].strip()
        elif lines[i].startswith('>') and (body or re.match('> (%s):' % '|'.join(FIELDS), lines[i])):
            body.append(lines[i])
        elif lines[i].strip():
            raise lost(i, 'a line that belongs to no field of its entry; start it with `>   ` below the field it continues')
        i += 1
    got, said = unquoted(body), re.match(r'(\S+), session (\S+)$', meta.get('said', ''))
    if 'Answer' not in got or not said:
        raise lost(start - 1, 'an entry without its `- said: <time>, session <id>` or its `> Answer:`; add the line')
    return Answer('', got.get('Question', ''), got['Answer'], norm(' '.join(got.values())), body, set(), said[1], said[2],
                  comma(meta.get('replaces', ''))), i


def parse_table(lines, i, key, lost):
    """The answers of the table whose header is line i, and the line after it."""
    if i + 1 >= len(lines) or not is_rule(lines[i + 1]):
        raise lost(i, 'a table row without a header')
    header, i, out = cells(lines[i]), i + 2, []
    while i < len(lines) and is_row(lines[i]):
        row, i = cells(lines[i]), i + 1
        if not any(row):
            continue
        if any(row[len(header):]):
            raise lost(i - 1, 'a row with more cells than its header; write a pipe inside a cell as `\\|`')
        ids = [t for t in re.split(r'[,\s]+', row[0]) if t and t != key]
        if not ids or not all(re.fullmatch(ID, id) and re.search(r'\d', id) for id in ids):
            raise lost(i - 1, 'the first cell "%s" holds no id' % short(row[0], 60))
        named = dict(zip([h.lower() for h in header], row))
        full = [c for c in row[1:] if c]
        reply = pick(header, row, r'\b(answer|choice|comment|decision|reply)\b', full[-1] if full else '')
        question = pick(header, row, r'\b(question|finding)\b', full[0] if full else '')
        body = ['> %s: %s' % (h, c) for h, c in zip(header[1:], row[1:]) if c]
        out += [(id, Answer('', question[0], ' · '.join(reply), norm(' '.join(row[1:])), body, set(),
                            replaces=comma(named.get('replaces', '')))) for id in ids]
    return out, i


def parse_answers(path, key):
    """Every answer of one file, as (raw id, Answer), in file order. What looks like an answer and is none is refused."""
    lines, out, i, entries = read(path).split('\n'), [], 0, set()

    def lost(i, why):
        return Unreadable('%s:%d: %s, so an answer would be lost' % (path, i + 1, why))

    while i < len(lines):
        head = re.fullmatch(r'(#+) +(%s)\s*' % ID, lines[i])
        after = next((l for l in lines[i + 1:] if l.strip()), '')
        if is_row(lines[i]):
            rows, i = parse_table(lines, i, key, lost)
            out += rows
        elif head and head[1] == '##' and after.startswith('- said:'):
            if head[2] in entries:
                raise lost(i, 'a second entry %s; give one of them the next free number' % head[2])
            entries.add(head[2])
            answer, i = parse_entry(lines, i + 1, lost)
            out.append((head[2], answer))
        elif lines[i].startswith('- said:') or (head and re.search(r'\d', head[2]) and not is_row(after)):
            raise lost(i, 'an entry needs a heading `## A<n>` with its `- said:` line below it')
        else:
            i += 1
    return out


def file_of(path, ref):
    """The file that `<file>#<id>` names, written in the answers file at `path`."""
    return os.path.realpath(os.path.join(os.path.dirname(path), ref.rpartition('#')[0]))


class Record:
    """Every answer of the files a plan lists."""

    def __init__(self, files):
        self.all, self.by_ident, owner, self.next = {}, {}, {}, {}
        for key, path in files:
            found = parse_answers(path, key)
            if not found:
                raise Unreadable('%s holds no answer: no `## <id>` entry and no table row' % path)
            for raw, answer in found:
                answer.id, ident = ('%s %s' % (key, raw) if key else raw), (os.path.realpath(path), raw)
                answer.replaces = [(key, path, r) for r in answer.replaces]
                old = self.all.get(answer.id)
                if old and owner[answer.id] != ident[0]:
                    raise Unreadable('id %s is in two answers files, %s and %s; in the `answers` key of the plan, give each '
                                     'its own key: `KEY=<path>`' % (answer.id, owner[answer.id], ident[0]))
                if old:
                    old.words += ' ' + answer.words
                    old.reply = '%s · %s' % (old.reply, answer.reply)
                    old.body += ['>'] + answer.body
                    old.replaces += answer.replaces
                    old.idents.add(ident)
                else:
                    answer.idents, owner[answer.id], self.all[answer.id] = {ident}, ident[0], answer
                self.by_ident[ident] = answer.id
        number = lambda item: [int(p) if p.isdigit() else p for p in re.split(r'(\d+)', item[0])]
        self.all = dict(sorted(self.all.items(), key=number))       # the order of the files never changes an output
        for answer in self.all.values():
            for key, path, name in answer.replaces:
                target = self.replaced(key, path, name)
                if target and target != answer.id:
                    self.next.setdefault(target, []).append(answer.id)
        for id in self.next:
            if id in self.after(id):
                raise Unreadable('%s and %s replace each other, so neither would count; correct their `replaces`'
                                 % (id, self.next[id][0]))
        self.live = [i for i in self.all if i not in self.next]

    def replaced(self, key, path, name):
        """The id that a `replaces` names: `<file>#<id>`, or an id of the same file."""
        _, mark, raw = name.rpartition('#')
        file = file_of(path, name) if mark else os.path.realpath(path)
        if file not in {f for f, _ in self.by_ident}:
            return None                 # this plan does not read that file, so the old answer binds nothing here
        found = self.by_ident.get((file, raw)) or self.by_ident.get((file, raw.removeprefix(key + ' ')))
        if not found:
            raise Unreadable('%s: `replaces` names %s, and %s holds no such id; name an answer of another file as '
                             '`<path of its file>#<id>`' % (path, name, file if mark else 'this file'))
        return found

    def find(self, idents):
        """The id under which this plan knows an answer of another plan."""
        return next((self.by_ident[i] for i in sorted(idents) if i in self.by_ident), None)

    def after(self, id):
        """Every answer that replaces this one, directly or through another."""
        out, todo = [], list(self.next.get(id, []))
        while todo:
            step = todo.pop(0)
            if step not in out:
                out.append(step)
                todo += self.next.get(step, [])
        return out

    def current(self, id):
        """The answers that count now for this one: two, when two plans changed it apart from each other."""
        return [i for i in self.after(id) or [id] if i not in self.next]

    def heirs(self, id, judged):
        """The current answers that a row still stands for: none on the way to them has a verdict of its own."""
        if id not in self.next:
            return [id]
        return [heir for new in self.next[id] if new not in judged for heir in self.heirs(new, judged)]

    def changed_by(self, path):
        """The file at this path replaces an answer of another file."""
        files = lambda id: {file for file, _ in self.all[id].idents}
        return any(path in files(new) - files(old) for old, news in self.next.items() for new in news)

    def named(self, text):
        """The current ids a text names, longest first, so `A12` never reads as `A1`."""
        ids = sorted(self.all, key=len, reverse=True)
        found = re.findall(r'(?<![\w.-])(?:%s)(?![\w-])' % '|'.join(map(re.escape, ids)), text) if ids else []
        return {id for id in found if id in self.live}
