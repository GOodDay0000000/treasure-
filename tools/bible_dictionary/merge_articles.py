import json, os, re, sys, collections

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
B = sys.argv[1]            # batches dir
OUT = sys.argv[2]          # app asset path
KRV = sys.argv[3]          # archived 개역개정 folder (copyright check only)

entries, problems, notes = [], [], []
for i in range(1, 7):
    src = json.load(open(os.path.join(B, f'in_{i}.json'), encoding='utf8'))
    p = os.path.join(B, f'out_{i}.json')
    if not os.path.exists(p):
        problems.append(f'batch {i}: missing output')
        continue
    out = json.load(open(p, encoding='utf8'))
    if [x['id'] for x in out] != [x['id'] for x in src]:
        problems.append(f'batch {i}: id mismatch ({len(out)} vs {len(src)})')
    for o in out:
        for f in ['title_ko', 'summary_ko']:
            if not str(o.get(f, '')).strip():
                problems.append(f"id {o.get('id')}: empty {f}")
        if len(o.get('summary_ko', '')) > 1100:
            problems.append(f"id {o['id']} {o['title_ko']}: summary {len(o['summary_ko'])} chars")
        if o.get('review_note'):
            notes.append((o['id'], o['title_ko'], o['review_note']))
        entries.append({
            'id': o['id'], 'term': o['term'], 'category': o['category'],
            'title': o['title_ko'].strip(),
            'aliases': [a.strip() for a in o.get('aliases', []) if a and a.strip()],
            'summary': o['summary_ko'].strip(),
            'dated': bool(o.get('dated')),
        })

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import editorial
entries = editorial.apply(entries)

# 같은 영문 표제어가 다른 한글로 번역됐는지 + 한글 제목 중복
titles = collections.Counter(e['title'] for e in entries)
dups = [t for t, n in titles.items() if n > 1]

# 개역개정 문구 그대로 인용 여부 (20자 이상 일치)
krv = set()
for b in os.listdir(KRV):
    for f in os.listdir(os.path.join(KRV, b)):
        for v in json.load(open(os.path.join(KRV, b, f), encoding='utf8')):
            v = re.sub(r'\s+', '', v)
            if len(v) >= 20:
                krv.add(v)
quoted = []
for e in entries:
    flat = re.sub(r'\s+', '', e['summary'])
    for v in krv:
        if v in flat:
            quoted.append((e['id'], e['title'], v[:30]))
            break

print('entries', len(entries), 'dated', sum(e['dated'] for e in entries))
print('by category', collections.Counter(e['category'] for e in entries))
print('avg summary chars', sum(len(e['summary']) for e in entries) // max(1, len(entries)))
print('PROBLEMS', problems)
print('DUP TITLES', dups)
print('KRV QUOTES', quoted)
print('REVIEW NOTES')
for n in notes:
    print(' ', n)

if '--write' in sys.argv and not problems and not quoted:
    doc = {
        'source': 'M.G. Easton, Illustrated Bible Dictionary, 3rd ed. (Thomas Nelson, 1897)',
        'license': 'Public Domain (original). Korean abridged translation by the Treasure app.',
        'entries': sorted(entries, key=lambda e: e['id']),
    }
    with open(OUT, 'w', encoding='utf8', newline='\n') as f:
        json.dump(doc, f, ensure_ascii=False, separators=(',', ':'))
    print('WROTE', OUT, os.path.getsize(OUT))
