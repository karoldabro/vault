"""Reading and writing the files, and small text helpers."""
import functools, re, sys

ID = r'[A-Za-z0-9][A-Za-z0-9_.-]*'


class Unreadable(Exception):
    """Exit 2: nothing can be said about the plan."""


class Refused(Exception):
    """Exit 1: the request or the plan breaks a rule."""


def norm(text):
    return re.sub(r'\s+', ' ', text).strip()


def short(text, size):
    text = norm(text)
    return text if len(text) <= size else text[:size - 1].rstrip() + '…'


def read(path, errors='strict'):
    try:
        with open(path, encoding='utf-8', errors=errors, newline='') as f:
            return f.read().replace('\r\n', '\n')
    except (OSError, UnicodeDecodeError) as exc:
        raise Unreadable('cannot read %s: %s' % (path, exc))


def peek(path):
    """A neighbour's text, or nothing: a broken file of another plan never blocks this one."""
    try:
        return read(path)
    except Unreadable:
        return ''


@functools.lru_cache(maxsize=None)
def note(text):
    """Say a thing once per run, beside the output."""
    print('note: ' + text, file=sys.stderr)


def write(path, text):
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text)


def split_front(text):
    m = re.match(r'---\n(.*?\n)?---(?:\n|\Z)', text, re.S)
    return (m[1] or '', text[m.end():]) if m else ('', text)


def front(text, key):
    """A frontmatter value without its comment. None when the key is absent."""
    for line in split_front(text)[0].split('\n'):
        if line.startswith(key + ':'):
            return re.sub(r'(^|\s)#.*$', '', line[len(key) + 1:]).strip().strip('"\'')
    return None


def comma(cell):
    return [part.strip() for part in cell.split(',') if part.strip()]


def is_row(line):
    return line.lstrip().startswith('|')


def is_rule(line):
    return bool(re.match(r'^\|[-:| ]*-[-:| ]*$', line.strip()))


def cells(line):
    line = re.sub(r'(?<!\\)\|\s*$', '', line.strip()[1:])
    return [norm(c.replace('\\|', '|')) for c in re.split(r'(?<!\\)\|', line)]
