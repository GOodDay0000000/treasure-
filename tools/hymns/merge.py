import json, sys, re
w = sys.argv[1]
nuri = {h['n']: h['name'] for h in json.load(open(w + r'\nuri.json', encoding='utf-8'))}
rup = json.load(open(w + r'\rup_hymn_mapping.json', encoding='utf-8'))
norm = lambda s: re.sub(r'[\s,.!?·\-]', '', s or '')
out = []
for n in range(1, 646):
    a = nuri.get(n, '')
    r = rup.get(str(n), {})
    b = r.get('title_ko', '')
    flag = '' if norm(a) == norm(b) else 'DIFF'
    out.append(f"{n}\t{a}\t{b}\t{r.get('title_en','')}\t{r.get('old_num','')}\t{flag}")
open(w + r'\merged.tsv', 'w', encoding='utf-8').write('\n'.join(out))
print(len(nuri), len(rup), sum(1 for l in out if l.endswith('DIFF')))
