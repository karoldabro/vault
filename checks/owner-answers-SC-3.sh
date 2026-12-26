#!/usr/bin/env bash
# SC-3 — `bin/answers.sh` on a real planning session: every dialog answer lands word for word, and an answer
# is not replaced on a bare yes, on an agent's words, or on words nobody said.
#
# Reads the newest transcripts of this machine and writes only in a temporary folder. It prints counts and
# never a word of a transcript.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
projects=${ANSWERS_TRANSCRIPTS:-$HOME/.claude/projects}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

python3 -I - "$projects" "$work" "$root/bin/answers.sh" <<'PY'
import glob, json, os, re, shutil, subprocess, sys
projects, work, answers = sys.argv[1:]
norm = lambda t: re.sub(r'\s+', ' ', t).strip()

def scan(path):
    """An independent reading: the dialog answers, what an agent wrote, what a person typed."""
    dialog, agent, human = {}, [], []             # a question asked again at another time is another answer
    text = open(path, encoding='utf-8', errors='replace').read()
    for line in text.split('\n') if '"answers":' in text else []:
        try:
            e = json.loads(line)
        except ValueError:
            continue
        r = e.get('toolUseResult')
        if isinstance(r, dict) and isinstance(r.get('answers'), dict) and not e.get('isSidechain'):
            for q, a in r['answers'].items():
                a = ', '.join(a) if isinstance(a, list) else a
                if a:
                    dialog[norm(q), norm(a), e.get('timestamp')] = 1
        content = (e.get('message') or {}).get('content') if isinstance(e.get('message'), dict) else None
        if e.get('type') == 'assistant' and isinstance(content, list):
            agent += [norm(b['text']) for b in content if isinstance(b, dict) and b.get('type') == 'text' and b.get('text')]
        if (e.get('origin') or {}).get('kind') == 'human' if isinstance(e.get('origin'), dict) else False:
            human.append(norm(content if isinstance(content, str) else ' '.join(b.get('text', '') for b in content or [] if isinstance(b, dict))))
    return dialog, agent, human

bare = re.compile(r'(?i)^(yes|go|ok|okay|approved?|agree|yes,? do it|looks good)[.!]?$')
tried = 0
for path in sorted(glob.glob(projects + '/*/*.jsonl'), key=os.path.getmtime, reverse=True)[:400]:
    dialog, agent, human = scan(path)
    yes = next((h for h in human if bare.match(h)), None)
    words = next((' '.join(a.split()[:14]) for a in agent if len(a.split()) > 20
                  and not any(' '.join(a.split()[:14]) in h for h in human)), None)
    if len(dialog) < 3 or not yes or not words:
        continue
    tried = 1
    break
if not tried:
    sys.exit('  no session on this machine has three dialog answers, a bare yes and a long reply')

sid = os.path.basename(path)[:-6]
plan = work + '/plan.md'
open(plan, 'w').write('---\ntype: plan\nstatus: proposed\n---\n\n# p\n')
env = dict(os.environ, CLAUDE_CODE_SESSION_ID=sid, ANSWERS_TRANSCRIPTS=projects)
run = lambda *a: subprocess.run([answers, *a], env=env, capture_output=True, text=True)
first = run('new', plan)
if first.returncode:
    sys.exit('  `new` failed with exit %d: %s' % (first.returncode, first.stderr[-300:]))
stored = open(work + '/answers.md', encoding='utf-8').read()
entries = re.findall(r'^## A\d+\n- said: .*?(?=^## A\d+\n- said: |\Z)', stored, re.M | re.S)
flat = {norm(re.sub(r'^> ?', '', e.split('\n\n', 1)[1], flags=re.M)) for e in entries}
lost = [k for k in dialog if not any('Question: %s Answer: %s' % k[:2] in e for e in flat)]
bad = []
if lost or len(entries) != len(dialog):
    bad.append('%d entries for %d dialog answers, %d not word for word' % (len(entries), len(dialog), len(lost)))
for name, said, why in (('a bare yes', yes, 'only a yes or a no'), ("an agent's words", words, 'no message the operator typed'),
                        ('words nobody said', 'zq never said these words zq', 'no message the operator typed')):
    got = run('record', plan, '--said', said, '--replaces', 'A1')
    if got.returncode != 1 or why not in got.stderr:
        bad.append('%s: exit %d, and the refusal does not say "%s"' % (name, got.returncode, why))
if open(work + '/answers.md', encoding='utf-8').read() != stored:
    bad.append('a refused command changed the file')
if bad:
    sys.exit('  ' + '\n  '.join(bad))
print('%d dialog answers of session %s recorded word for word; three false replacements refused' % (len(dialog), sid[:8]))
PY
