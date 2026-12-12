"""성경 66권 머리말(소개·내용 구분·그리스도와 이 책·저자 견해)을 assets/data/book_info.json에 합친다 (2026-12-12).

out_1..3.json: [{key, intro, christ, authorNote, outline:[{from,to,title}]}] — 사람이 검토하는 원본 (직접 쓴 글, 다른 해설서 옮기지 않음)
기준: CONTENT_POLICY.md — 저자·연대가 갈리면 전통 견해 + '다르게 보는 학자도 있다' (authorNote)
검사: 내용 구분이 1장부터 끝 장까지 빈틈·겹침 없이 이어지는지, 글 속 구절 표시가 실제 있는 장·절인지.
실행: python tools/book_intro/merge.py [--write]
"""
import glob
import json
import os
import sys

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, 'tools', 'bible_dictionary'))
sys.argv, argv = [sys.argv[0]], sys.argv           # check_refs는 인자를 읽으므로 잠시 비움
from check_refs import check  # noqa: E402
sys.argv = argv

P = os.path.join(ROOT, 'assets', 'data', 'book_info.json')
info = json.load(open(P, encoding='utf8'))
items = [x for p in sorted(glob.glob(os.path.join(HERE, 'out_*.json'))) for x in json.load(open(p, encoding='utf8'))]
problems = []
if sorted(x['key'] for x in items) != sorted(info):
    problems.append('book keys differ')
for x in items:
    k, n = x['key'], info[x['key']]['chapters']
    exp = 1
    for s in x['outline']:
        if s['from'] != exp or s['to'] < s['from']:
            problems.append(f'{k}: outline gap/overlap at {s}')
        exp = s['to'] + 1
    if exp != n + 1:
        problems.append(f'{k}: outline ends at {exp - 1}, book has {n}')
    for f in ('intro', 'christ', 'authorNote'):
        bad = check(x.get(f, ''))
        if bad:
            problems.append(f'{k}.{f}: bad refs {bad}')
    if not x['intro'] or not x['christ']:
        problems.append(f'{k}: empty intro/christ')
print('books', len(items), 'PROBLEMS', problems)
if '--write' in sys.argv and not problems:
    for x in items:
        info[x['key']].update(intro=x['intro'], christ=x['christ'], authorNote=x.get('authorNote', ''), outline=x['outline'])
    with open(P, 'w', encoding='utf8', newline='\n') as f:
        json.dump(info, f, ensure_ascii=False, indent=1)
    print('WROTE', P)
