"""성경 사전에 용어를 더한다 (2026-12-12 2차: 도량형·화폐, 동식물, 물건·옷, 절기·제사·풍습, 직분·무리, 지형 149항목).

원본: 이스턴 성경 사전 1897 (공개 도메인), Hugging Face JWBickel/BibleDictionaries 'Easton's Bible Dictionary.jsonl'
고르기·나누기: in_1..5.json (term, group, source_text) → 한글 요약 out_1..5.json (title_ko, aliases, summary_ko, dated, review_note)
검사: 빈 칸·길이·id 순서·기존 항목과 제목 겹침. 통과하면 --write 로 assets/data/bible_dictionary_ko.json 뒤에 붙인다.

실행: python tools/bible_dictionary/add_terms.py <배치 폴더> [--write]
"""
import collections
import json
import os
import sys

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, 'assets', 'data', 'bible_dictionary_ko.json')
B = sys.argv[1]

doc = json.load(open(OUT, encoding='utf8'))
old = doc['entries']
old_ids = {e['id'] for e in old}
old_terms = {e['term'].lower() for e in old}

new, problems, notes = [], [], []
for i in range(1, 6):
    src = json.load(open(os.path.join(B, f'in_{i}.json'), encoding='utf8'))
    p = os.path.join(B, f'out_{i}.json')
    if not os.path.exists(p):
        problems.append(f'batch {i}: missing output')
        continue
    out = json.load(open(p, encoding='utf8'))
    if [x['id'] for x in out] != [x['id'] for x in src]:
        problems.append(f'batch {i}: id mismatch ({len(out)} vs {len(src)})')
    for o in out:
        for f in ('title_ko', 'summary_ko'):
            if not str(o.get(f, '')).strip():
                problems.append(f"id {o.get('id')}: empty {f}")
        if len(o.get('summary_ko', '')) > 1100:
            problems.append(f"id {o['id']} {o['title_ko']}: summary {len(o['summary_ko'])} chars")
        if o['id'] in old_ids or o['term'].lower() in old_terms:
            problems.append(f"id {o['id']} {o['term']}: already in dictionary")
        if o.get('review_note'):
            notes.append((o['id'], o['title_ko'], o['review_note']))
        new.append({
            'id': o['id'], 'term': o['term'], 'category': 'term',
            'title': o['title_ko'].strip(),
            'aliases': [a.strip() for a in o.get('aliases', []) if a and a.strip()],
            'summary': o['summary_ko'].strip(),
            'dated': bool(o.get('dated')),
            'note': '',
        })

titles = collections.Counter(e['title'] for e in old + new)
dups = [t for t, n in titles.items() if n > 1]
print('new', len(new), 'dated', sum(e['dated'] for e in new),
      'avg chars', sum(len(e['summary']) for e in new) // max(1, len(new)))
print('PROBLEMS', problems)
print('DUP TITLES', dups)
print('REVIEW NOTES')
for n in notes:
    print(' ', n)

if '--write' in sys.argv and not problems:
    doc['entries'] = sorted(old + new, key=lambda e: e['id'])
    with open(OUT, 'w', encoding='utf8', newline='\n') as f:
        json.dump(doc, f, ensure_ascii=False, separators=(',', ':'))
    print('WROTE', OUT, len(doc['entries']), 'entries', os.path.getsize(OUT))
