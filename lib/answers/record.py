"""Copy what the operator said from the transcript into the answers file."""
import fcntl, glob, json, os, re, sys
from dataclasses import dataclass

from check import Check
from plans import Plan, holds, runs
from store import Record, quoted
from texts import Refused, Unreadable, front, norm, read, short, split_front, write

# A reply made of these words alone agrees or refuses, and says nothing new.
BARE = set('yes y yep yeah no nope ok okay k sure go ahead do it that this please thanks thank you approve approved agree '
           'agreed fine good great perfect looks sounds lgtm correct right continue proceed keep mine my answer leave as is '
           'not don t dont change the same old one i we you with works for me tak nie zmieniaj zostaw dobrze dawaj zgoda si sí vale claro'.split())


@dataclass
class Said:
    """One thing the operator said: a dialog answer or a typed message."""
    question: str
    text: str
    time: str
    meaning: str = ''
    notes: str = ''
    typed: bool = True
    dialog: bool = False


GAP = '[pasted text left out]'
FIRST = '(none: the first message of the session)'


def dicts(value):
    return [v for v in value if isinstance(v, dict)] if isinstance(value, list) else []


def word(value):
    """A string of the transcript, or nothing. Half of a cut emoji cannot be written to a file, so it becomes `?`."""
    return value.encode('utf-8', 'replace').decode() if isinstance(value, str) else ''


def person_text(content):
    """The words of a message without pasted text. A paste ends at the closing tag with its own id."""
    text = '\n'.join(word(b.get('text')) for b in dicts(content) if b.get('type') == 'text') or word(content)
    text = re.sub(r'<pasted_content\b([^>]*)>.*?(?:</pasted_content\b\1>|\Z)', GAP, text, flags=re.S)
    text = re.sub(r'<(command-name|command-message|system-reminder|local-command-\w+)>.*?</\1>', '', text, flags=re.S)
    return re.sub(r'</?command-args>', '', text).strip()


def chosen(answer, question):
    """The options an answer names, and what was typed beside them."""
    options = {word(o.get('label')): word(o.get('description')) for o in dicts(question.get('options'))}
    if answer in options:
        return {answer: options[answer]}, ''
    got, rest = {}, answer
    while question.get('multiSelect') and rest:
        label = next((l for l in sorted(options, key=len, reverse=True) if l and (rest == l or rest.startswith(l + ', '))), None)
        if not label:
            break
        got[label], rest = options[label], rest[len(label) + 2:]
    return got, rest


def transcript():
    sid = os.environ.get('CLAUDE_CODE_SESSION_ID', '')
    if not re.fullmatch(r'[\w-]+', sid):
        raise Unreadable('CLAUDE_CODE_SESSION_ID names no session, so its transcript cannot be read')
    root = os.environ.get('ANSWERS_TRANSCRIPTS') or os.path.expanduser('~/.claude/projects')
    found = glob.glob(os.path.join(glob.escape(root), '*', sid + '.jsonl'))
    if not found:
        raise Unreadable('no transcript of session %s under %s' % (sid[:8], root))
    return sid[:8], found[0]


def human(entry):
    origin = entry.get('origin')
    return isinstance(origin, dict) and origin.get('kind') == 'human'


def dialog(entry):
    """The answered questions of one dialog."""
    result = entry['toolUseResult']
    for q in dicts(result.get('questions')):
        question = q.get('question') if isinstance(q.get('question'), str) else ''
        answer = result['answers'].get(question)
        answer = ', '.join(map(word, answer)) if isinstance(answer, list) else word(answer)
        if answer:
            got, rest = chosen(answer, q)
            meaning = '\n'.join(got.values()) if len(got) < 2 else '\n'.join('%s: %s' % g for g in got.items())
            notes = word(field_of(field_of(result, 'annotations'), question).get('notes'))
            yield Said(word(question), person_text(answer) if rest else answer, '', meaning, person_text(notes), bool(rest), True)


def field_of(entry, name):
    return entry[name] if isinstance(entry.get(name), dict) else {}


def spoken(path):
    """Everything the operator said in a session, in order. Agents, summaries and tool output never count."""
    out, last, broken = [], '', 0
    for line in filter(str.strip, read(path, errors='replace').split('\n')):
        try:
            entry = json.loads(line)
        except ValueError:
            entry = None
        if not isinstance(entry, dict):
            broken += 1
            continue
        if entry.get('isSidechain') or entry.get('isMeta') or entry.get('isCompactSummary'):
            continue
        message, attached, text, said = field_of(entry, 'message'), field_of(entry, 'attachment'), '', []
        if entry.get('type') == 'assistant':
            last = person_text(message.get('content')) or last
        elif isinstance(field_of(entry, 'toolUseResult').get('answers'), dict):
            said = list(dialog(entry))
        elif entry.get('type') == 'user' and human(entry):
            text = person_text(message.get('content'))
        elif attached.get('type') == 'queued_command' and human(attached):
            text = person_text(attached.get('prompt'))
        if text and text != GAP:
            said = [Said(last or FIRST, text, '')]
        for one in said:
            one.time = str(entry.get('timestamp') or 'unknown')
            out.append(one)
    if broken:
        print('note: skipped %d unreadable transcript line(s)' % broken, file=sys.stderr)
    return out


def bare(text):
    return set(re.sub(r'[^\w\s]', ' ', text.replace(GAP, '')).casefold().split()) <= BARE


def key_value(plan, files):
    """The value of the `answers` key that names these files: relative inside the plans folder, else from the home folder."""
    odd = next((p for _, p in files if re.search(r',|=| #', p)), None)
    if odd:
        raise Unreadable('the `answers` key of %s cannot name %s; take the comma, `=` or ` #` out of that path' % (plan.path, odd))
    near, home = (plan.shelf() or plan.folder) + os.sep, os.path.expanduser('~') + os.sep
    show = lambda p: os.path.relpath(p, plan.folder) if p.startswith(near) else p.replace(home, '~/', 1)
    return '[%s]' % ', '.join((k + '=' if k else '') + show(p) for k, p in files)


def store_of(owner):
    """The file new answers go to, never the own file of a plan that hands this one an answer, and the list with it."""
    theirs = {os.path.realpath(giver.beside()) for giver, *_ in owner.handed()}
    home = next((path for _, path in owner.files if os.path.realpath(path) not in theirs), None)
    return (home, owner.files) if home else (owner.beside(), [('', owner.beside())] + owner.files)


def holder(record, said):
    """The id of the entry that holds this very answer. Its time tells it from the same words said again."""
    return next((a.id for a in record.all.values() if a.said == said.time and norm(a.reply) == norm(said.text)
                 and norm(a.question) == norm(said.question)), None)


def set_key(plan, value):
    with open(plan.path) as lock:       # `pm-plan.sh set` takes the same lock, and another run may have added the key
        fcntl.flock(lock, fcntl.LOCK_EX)
        text = read(plan.path)
        if not split_front(text)[0]:
            raise Unreadable('%s has no frontmatter, so it cannot name its answers' % plan.path)
        if front(text, 'answers') is not None:
            text = re.sub(r'^answers:.*$', lambda _: 'answers: ' + value, text, count=1, flags=re.M)
        else:
            text = re.sub(r'\n---(\n|\Z)', lambda m: '\nanswers: %s\n---%s' % (value, m[1]), text, count=1)
        write(plan.path, text)


def entry_text(id, said, session, replaces):
    out = ['## ' + id, '- said: %s, session %s' % (said.time, session)]
    out += ['- replaces: ' + ', '.join(replaces)] if replaces else []
    out += [''] + quoted('Question', said.question) + quoted('Answer', said.text)
    out += quoted('Meaning', said.meaning) if said.meaning else []
    out += quoted('Notes', said.notes) if said.notes else []
    return '\n'.join(out) + '\n'


HEAD = """---
type: answers
tags: [answers]
---

# The operator's answers

Written by `bin/answers.sh record`. An entry is never edited: a new answer replaces an old one.
"""


class Store:
    """Appends to the answers file of a plan, or of its master, so every session of a feature reads the same file.
    A lock on the folder lets two sessions at once both land."""

    def __init__(self, plan, session):
        self.plan, self.owner, self.session, self.notes = plan, plan.master or plan, session, []
        self.path, self.files = store_of(self.owner)
        self.value = key_value(self.owner, self.files)      # fails before a word is written
        listed = {os.path.realpath(path) for _, path in self.files}
        self.extra = [f for f in plan.files if os.path.realpath(f[1]) not in listed]

    def __enter__(self):
        try:
            self.lock = os.open(os.path.dirname(self.path), os.O_RDONLY)
        except OSError as exc:
            raise Unreadable('the folder of the answers file is missing: %s' % exc)
        if not os.path.exists(self.path):
            self.notes.append('started the answers file %s' % self.path)
        fcntl.flock(self.lock, fcntl.LOCK_EX)
        self.reread()
        return self

    def __exit__(self, *_):
        if os.path.exists(self.path) and self.files != self.owner.files:
            set_key(self.owner, self.value)
        os.close(self.lock)

    def add(self, text):
        old = read(self.path) if os.path.exists(self.path) else ''
        with open(self.path, 'a', encoding='utf-8', newline='') as f:
            f.write(('' if old else HEAD) + ('\n' if (old or HEAD).endswith('\n') else '\n\n') + text)

    def reread(self):
        self.record = Record([f for f in self.files + self.extra if f[1] != self.path or os.path.exists(self.path)])
        self.key = next(k for k, p in self.files if p == self.path)

    def reference(self, id):
        """How an entry names an answer, whatever key a later reader gives to that answer's file."""
        here = os.path.realpath(self.path)
        return [raw if path == here else '%s#%s' % (os.path.relpath(path, os.path.dirname(here)), raw)
                for path, raw in sorted(self.record.all[id].idents)]

    def append(self, said, replaces=()):
        numbers = [int(m[1]) for a in self.record.all.values() for _, raw in a.idents if (m := re.fullmatch(r'A(\d+)', raw))]
        raw = 'A%d' % (max(numbers, default=0) + 1)
        self.add(entry_text(raw, said, self.session, [r for id in replaces for r in self.reference(id)]))
        self.reread()
        return '%s %s' % (self.key, raw) if self.key else raw

    def quotes(self, id, question):
        """The question holds the old answer, or at least four words in a row of it."""
        his, asked = (re.sub(r'\s*\(recommended\)', '', norm(t).casefold()) for t in (self.record.all[id].reply, question))
        return holds(his, asked.replace('\\|', '|')) or bool(runs(his) & runs(asked))

    def dialog(self, said):
        """Record a dialog answer. Only the option `Change it` replaces the one answer its question names and quotes, for
        another plan of this session may use the same id."""
        if holder(self.record, said):
            return
        named = self.record.named(said.question)
        change = re.match(r'Change it\b', said.text) and not said.typed
        old = [i for i in named if len(named) == 1 and self.quotes(i, said.question)]
        before = next((i for i in reversed(self.record.live) if self.record.all[i].session == self.session
                       and norm(self.record.all[i].question) == norm(said.question)), None)
        id = self.append(said, old if change else ())
        if before and norm(self.record.all[before].reply) != norm(said.text):
            self.notes.append('%s answers the question of %s again, and both stand; when it changes %s, ask the change '
                              'question' % (id, before, before))
        if change and not old:
            self.notes.append('%s changes an answer, and its question names %s; both stand until a question names one '
                              'current id and quotes its words' % (id, ', '.join(sorted(named)) or 'no current id'))
        elif old and said.typed:
            self.notes.append('%s was typed in reply to a question about %s, and both stand. When it changes %s, run: '
                              'bin/answers.sh record %s --said "<his words>" --replaces %s'
                              % (id, old[0], old[0], self.plan.path, old[0]))

    def typed(self, all_said, words, old):
        found = {}
        for s in all_said:
            if s.typed and norm(words) and norm(words) in norm(s.text):
                found.setdefault(norm(s.text), []).append(s)
        found = {t: same for t, same in found.items() if t == norm(words)} or found     # a short reply is found by itself
        if len(found) != 1:
            raise Refused('%s; copy a longer piece of one message, letter for letter' % (
                '%d different messages hold these words' % len(found) if found else 'no message the operator typed holds these words'))
        same = next(iter(found.values()))
        if not old:
            said = next((s for s in same if not holder(self.record, s)), same[-1])
            return holder(self.record, said) or self.append(said)
        if old not in self.record.live:
            now = self.record.current(old)
            raise Refused('%s is replaced already; replace %s instead' % (old, ' or '.join(now)) if now != [old] else
                          'no answers file holds %s; the current ids are %s' % (old, ', '.join(self.record.live)))
        if bare(same[0].text):
            raise Refused('"%s" is only a yes or a no; ask the change question' % short(same[0].text, 40))
        meant = [s for s in same if old in self.record.named(s.text) or (
            self.record.named(s.question) == {old} and self.quotes(old, s.question))]
        if not meant:
            raise Refused('this message does not name %s, and neither does the question before it with his old words; '
                          'ask the change question' % old)
        held = holder(self.record, meant[-1])
        return self.append(meant[-1], [old] + ([held] if held and held != old else []))


def record(plan, words, old):
    """Store the dialog answers, and the message that holds the words. Returns all he said, and the session."""
    session, path = transcript()
    everything = spoken(path)
    dialogs = [s for s in everything if s.dialog]
    if dialogs or words is not None:
        with Store(plan, session) as store:
            for said in dialogs:
                store.dialog(said)
            if words is not None:
                print('recorded %s' % store.typed(everything, words, old))
            for note in store.notes:
                print('note: ' + note)
    return everything, session


def cmd_record(plan, args):
    if args.replaces and not args.said:
        raise Refused('--replaces needs --said "<his words>"')
    record(plan, args.said or None, args.replaces)
    return 0


def fill(plan, session):
    """Add the ids without a row to the verdict file, and return every id to judge."""
    judged = Check(plan, '', set()).judged
    plan.verdicts.lines += [i + '\t' * 5 for i in judged if i not in plan.verdicts.rows]
    plan.verdicts.save(session=session)
    return judged


def settle(path, session=True):
    """Write every file the plan must read into its `answers` key, and return the plan."""
    plan = Plan(path, session)
    while plan.unlisted:        # a file that is added may be changed by one more file
        set_key(plan, key_value(plan, plan.files + plan.unlisted))
        plan = Plan(path, session)
    if plan.unset() or (session and plan.setting is None and not plan.files):
        set_key(plan, key_value(plan, plan.files) if plan.files else 'none')
        plan = Plan(path, session)
    return plan


def cmd_new(plan, args):
    everything, session = record(plan, None, None)
    if plan.master:
        master = settle(plan.master.path, session=False)
        if master.files and not os.path.exists(master.verdict_path):
            fill(master, session)
    plan = settle(plan.path)
    held = Record(plan.files)
    loose = [s for s in everything if not s.dialog and not holder(held, s)]
    if loose:
        print('Typed by the operator and in no answers file. Record each one that decides something, with '
              '`bin/answers.sh record %s --said "<his words>"`:' % plan.path)
        print('\n'.join('- ' + short(s.text, 200) for s in loose))
    if not plan.files:
        print('answers: no answers on file')
        return 0
    print('answers: %d to judge in %s' % (len(fill(plan, session)), plan.verdict_path))
    return 0
