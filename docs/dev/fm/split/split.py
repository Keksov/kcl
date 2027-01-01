"""The division of fv.fm.sh into fv.fm.sh + fv.fm.PART.sh (kcl/docs/dev/fm/SPLIT_PLAN.md), text moved as it is.

  python split.py cut UNIT OUTDIR          cut the one-file UNIT (OUTDIR may be its own folder)
  python split.py check UNIT DIR           the parts in DIR, put back in the old order, are UNIT byte for byte?
  python split.py carry REPO BASE BRANCH DIR
      work made on the one-file unit, taken over the division: REPO's commits BASE and BRANCH (both one file)
      are cut too, and BASE -> BRANCH is merged into each part as it is in DIR now. Files are written only
      without `--dry`; a conflict stands in the file as git writes it. Status 1 when there is one.
      BASE is the commit BRANCH began at (git merge-base). Only fv.fm.sh is taken over; the other
      files the branch changed are named.

Nothing of the old text is rewritten; added are the heads of the parts and, in the core, two lines."""
import os, re, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SEC = re.compile(r'^# -{4} (.*?) ?-*$')
USES = 'kk.uses kklass_pascal fv.app '   # (how the line begins after which the parts are loaded)
WHAT = {
    'panel': ['the panel\'s model and painter, details on demand, navigation, selection,', 'counting, quick search, the command line, F3 / F4'],
    'ops': ['the path checks, F7 and F8\'s questions, the jobs, verify and errors,', 'delete'],
    'copy': ['copy, names longer than the runtime\'s, conflicts, move and rename'],
    'plug': ['plugins, the file a plugin stands on, the gate, out of a plugin,', 'whole archives, a new archive, the test'],
    'box': ['the menu, the key list, the settings and their box, bookmarks, places', 'and their window'],
}


def read(f):
    return open(f, encoding='utf-8', newline='').read()


def write(f, t):
    with open(f, 'w', encoding='utf-8', newline='') as h:
        h.write(t)


def key(title):
    return re.sub(r'\W+', ' ', title.split('(')[0]).strip().lower()


def table():
    part, order = {}, []
    for l in read(os.path.join(HERE, 'parts.txt')).splitlines():
        if l.strip() and not l.startswith('#'):
            p, k = l.split(': ', 1)
            part[k.strip()] = p
            if p not in order:
                order.append(p)
    return part, order


PART, ORDER = table()


def name(p):
    return 'fv.fm.sh' if p == 'core' else 'fv.fm.' + p + '.sh'


def head(p):
    return ['#!/usr/bin/env bash',
            '[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.' + p + '.sh}../../kbool.sh" || return',
            'kk.unit fv.fm.' + p + ' || return $__kk_unit_rc', '',
            '# A part of fv.fm, loaded by fv.fm.sh: `kk.uses fv.fm`, never this unit alone',
            '# (that gives its functions without the rest of kfm). In it:',
            *('# ' + w for w in WHAT[p]), '']


def sect(l):
    return SEC.match(l) if len(l) > 60 or l.endswith('---') else None


def uses_at(lines):
    at = [i for i, l in enumerate(lines) if l.startswith(USES)]
    if len(at) != 1:
        sys.exit('split.py: %d lines begin with "%s"' % (len(at), USES))
    return at[0]


def uses():
    return ['# (the parts of this unit, each in a file of its own: see its head)',
            'kk.uses ' + ' '.join('fv.fm.' + p for p in ORDER if p != 'core') + ' || return']


def sections(lines):
    """[(title key, first line, end)] of the one-file unit"""
    s = [(0, 'head')] + [(i, key(sect(l).group(1))) for i, l in enumerate(lines) if sect(l)]
    bad = [k for _, k in s if k not in PART]
    if bad or len({k for _, k in s}) != len(s):
        sys.exit('split.py: a section not in parts.txt, or one twice: %s' % (bad or [k for _, k in s]))
    return [(k, i, s[n + 1][0] if n + 1 < len(s) else len(lines)) for n, (i, k) in enumerate(s)]


def cut(text):
    """{part: its file's text}"""
    lines = text.split('\n')
    buf = {p: [] if p == 'core' else head(p) for p in ORDER}
    for k, a, b in sections(lines):
        buf[PART[k]] += lines[a:b]
    i = uses_at(buf['core'])
    buf['core'][i + 1:i + 1] = uses()
    out = {}
    for p, l in buf.items():
        t = '\n'.join(l)
        out[p] = t if t.endswith('\n') else t + '\n'
    return out


def check(text, d):
    lines = text.split('\n')
    rest = {}
    for p in ORDER:
        t = read(os.path.join(d, name(p))).split('\n')
        if p == 'core':
            i = uses_at(t)
            assert t[i + 1:i + 3] == uses(), 'the core: other lines added'
            del t[i + 1:i + 3]
        else:
            n = len(head(p))
            assert t[:n] == head(p), p + ': another head'
            del t[:n]
        rest[p] = t
    out = []
    for k, a, b in sections(lines):
        p = PART[k]
        out += rest[p][:b - a]
        del rest[p][:b - a]
    left = {p: l for p, l in rest.items() if any(l)}
    same = '\n'.join(out) == text
    print('the parts joined are the old file: %s; left over: %s' % (same, left or 'nothing'))
    return same and not left


def carry(repo, base, branch, d, dry):
    def show(rev):
        r = subprocess.run(['git', '-C', repo, 'show', rev + ':fv.fm/fv.fm.sh'], stdin=subprocess.DEVNULL, capture_output=True)
        if r.returncode:
            sys.exit(r.stderr.decode())
        return cut(r.stdout.decode('utf-8'))

    def git(*a):
        return subprocess.run(['git', '-C', repo, *a], stdin=subprocess.DEVNULL, capture_output=True)
    if git('merge-base', '--is-ancestor', base, branch).returncode:
        sys.exit('split.py: %s is not an ancestor of %s: give the commit the branch began at' % (base, branch))
    gone = [name(p) for p in ORDER if not os.path.isfile(os.path.join(d, name(p)))]
    if gone:
        sys.exit('split.py: not in %s: %s' % (d, ' '.join(gone)))
    other = git('diff', '--name-only', base, branch, '--', ':/', ':!fv.fm/fv.fm.sh').stdout.decode('utf-8').split('\n')[:-1]
    if other:
        print('not taken over by this script, %d other files the branch changed: %s' % (len(other), ' '.join(other)))
    b, x, bad = show(base), show(branch), 0
    if b == x:
        print('fv.fm.sh is the same in both')
    with tempfile.TemporaryDirectory() as tmp:
        for p in ORDER:
            if b[p] == x[p]:
                continue
            f = os.path.join(d, name(p))
            for n, t in (('now', read(f)), ('base', b[p]), ('branch', x[p])):
                write(os.path.join(tmp, n), t)
            r = subprocess.run(['git', 'merge-file', '-p', '-L', 'now', '-L', 'base', '-L', 'branch'] +
                               [os.path.join(tmp, n) for n in ('now', 'base', 'branch')],
                               stdin=subprocess.DEVNULL, capture_output=True)
            if r.returncode < 0 or r.returncode > 127:
                sys.exit(r.stderr.decode())
            print('%-16s conflicts %d' % (name(p), r.returncode))
            bad += r.returncode
            if not dry:
                write(f, r.stdout.decode('utf-8'))
    return bad


def main(a):
    dry = '--dry' in a
    a = [x for x in a if x != '--dry']
    if len(a) == 3 and a[0] == 'cut':
        for p, t in cut(read(a[1])).items():
            write(os.path.join(a[2], name(p)), t)
            print('%-16s %6d lines %6.1f KB' % (name(p), t.count('\n'), len(t.encode()) / 1024))
        return 0
    if len(a) == 3 and a[0] == 'check':
        return 0 if check(read(a[1]), a[2]) else 1
    if len(a) == 5 and a[0] == 'carry':
        return 1 if carry(*a[1:], dry) else 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
