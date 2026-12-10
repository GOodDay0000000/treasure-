import json, sys, re, os
S = sys.argv[1]; APP = sys.argv[2]; OUT = sys.argv[3]
sys.path.insert(0, os.path.join(S, 'scripts'))
from spec import SPEC
W = os.path.join(S, 'web')
nuri = {h['n']: h['name'] for h in json.load(open(os.path.join(W, 'nuri.json'), encoding='utf-8'))}
rup = json.load(open(os.path.join(W, 'rup_hymn_mapping.json'), encoding='utf-8'))
norm = lambda s: re.sub(r'[\s,.!?·\-()]', '', s or '')
books = set(os.listdir(os.path.join(APP, 'assets', 'bible', 'korv')))
out, report = [], []
seen = set()
DROP = {1, 15, 79, 153, 221, 301, 304, 315, 324, 413, 449, 540, 545, 593, 606, 608}
for n, en, author, year, refs in SPEC:
    assert n not in seen, n; seen.add(n)
    if n in DROP: continue
    ko = nuri[n]; ko2 = rup[str(n)]['title_ko']
    jk_title = None
    try:
        jk = json.load(open(os.path.join(W, 'jk', f'{n:03d}.json'), encoding='utf-8'))
        jk_title = jk.get('title_from_file') or jk.get('title')
    except Exception:
        pass
    agree = [norm(ko2)[:6] == norm(ko)[:6]]
    if jk_title is not None:
        agree.append(norm(ko)[:6] in norm(jk_title) or norm(jk_title)[:6] in norm(ko))
    srcs = ['github.com/nuri218/hymn-player-web', 'github.com/rupang21/hymnEngKorean']
    if jk_title is not None and agree[-1]:
        srcs.append('github.com/joshuakeum9-cell/hymnal (score file title)')
    rl = []
    for part in refs.split(';'):
        part = part.strip()
        m = re.fullmatch(r'(\w+) (\d+):(\d+)(?:-(\d+))?', part)
        assert m, part
        b, ch, v1 = m.group(1), int(m.group(2)), int(m.group(3))
        v2 = int(m.group(4) or v1)
        assert b in books, b
        verses = json.load(open(os.path.join(APP, 'assets', 'bible', 'korv', b, f'{ch}.json'), encoding='utf-8'))
        assert 1 <= v1 <= v2 <= len(verses), (n, part, len(verses))
        rl.append({'book': b, 'ch': ch, 'v1': v1, 'v2': v2})
        report.append(f'{n}\t{ko}\t{part}\t{verses[v1-1][:40]}')
    cands = [ko2, ko] + ([jk_title] if jk_title else [])
    maj = next((norm(c) for c in cands if sum(norm(c) == norm(d) for d in cands) >= 2), norm(ko))
    best = max((c for c in cands if norm(c) == maj), key=lambda c: (c == ko, c.count(' ')))
    if best != ko: print('title choice', n, repr(ko), '->', repr(best))
    o = {'n': n, 'ko': best}
    if en: o['en'] = en
    if author: o['author'] = author
    if year: o['year'] = year
    o['refs'] = rl
    if jk_title and norm(jk_title) == norm(best) and len(srcs) == 2: srcs.append('github.com/joshuakeum9-cell/hymnal (score file title)')
    o['src'] = ', '.join(srcs)
    out.append(o)
    if not all(agree):
        print('TITLE MISMATCH', n, ko, ko2, jk_title)
out.sort(key=lambda x: x['n'])
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, 'w', encoding='utf-8', newline='\n') as f:
    f.write('[\n' + ',\n'.join(json.dumps(o, ensure_ascii=False) for o in out) + '\n]\n')
open(os.path.join(W, 'refcheck.tsv'), 'w', encoding='utf-8').write('\n'.join(report))
nb = sorted({r['book'] for o in out for r in o['refs']})
print('hymns', len(out), 'refs', sum(len(o['refs']) for o in out), 'books', len(nb))
print('3-source', sum(1 for o in out if 'joshuakeum9' in o['src']))
print(' '.join(nb))
