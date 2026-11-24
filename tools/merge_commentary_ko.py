"""
교부 주석 한글 요약 번역을 앱 주석 파일에 병합.

사용: python tools/merge_commentary_ko.py <번역 묶음 폴더> [--krv <개역개정 보관 폴더>] [--write]
  <번역 묶음 폴더>/in/NN.json  : [{key, ref, by, text}]  (번역 의뢰 원문)
  <번역 묶음 폴더>/out/NN.json : {"items": {key: 한글 요약}, "flags": [{key, note}]}
  key = "book/chapter/verseKey"

검사: 원문과 키 일치, 빈 요약, 길이, (--krv 주면) 개역개정 구절 20자 이상 그대로 인용 여부
--write: assets/data/commentary/{book}/{chapter}.json 의 korean_verses 에 기록
"""
import json, os, re, sys, pathlib, collections

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
ROOT = pathlib.Path(__file__).resolve().parent.parent
COMMENTARY = ROOT / 'assets' / 'data' / 'commentary'

src = pathlib.Path(sys.argv[1])
krv_dir = sys.argv[sys.argv.index('--krv') + 1] if '--krv' in sys.argv else None
write = '--write' in sys.argv

merged, problems, flags, done = {}, [], [], []
for inp in sorted((src / 'in').glob('*.json')):
    outp = src / 'out' / inp.name
    if not outp.exists():
        continue
    want = {x['key'] for x in json.load(open(inp, encoding='utf-8'))}
    out = json.load(open(outp, encoding='utf-8'))
    got = out.get('items', {})
    if set(got) != want:
        problems.append(f'{inp.name}: key mismatch (missing {len(want - set(got))}, extra {len(set(got) - want)})')
        continue
    empty = [k for k, v in got.items() if not v.strip()]
    if empty:
        problems.append(f'{inp.name}: {len(empty)} empty')
        continue
    merged.update({k: v.strip() for k, v in got.items()})
    flags += [(inp.name, f['key'], f['note']) for f in out.get('flags', [])]
    done.append(inp.name)

def verse_set(root):
    s = set()
    for b in os.listdir(root):
        for f in os.listdir(os.path.join(root, b)):
            for v in json.load(open(os.path.join(root, b, f), encoding='utf-8')):
                v = re.sub(r'\s+', '', v)
                if len(v) >= 20:
                    s.add(v)
    return s


quoted = []
if krv_dir:
    # 개역한글(공개 도메인)과 문장이 같은 구절은 문제없으므로 개역개정에만 있는 문구만 검사
    krv = verse_set(krv_dir) - verse_set(ROOT / 'assets' / 'bible' / 'korv')
    for k, v in merged.items():
        flat = re.sub(r'\s+', '', v)
        if any(q in flat for q in krv):
            quoted.append(k)

lens = sorted(len(v) for v in merged.values()) or [0]
print(f'batches done {len(done)}: {" ".join(done)}')
print(f'items {len(merged)}  len min/median/max {lens[0]}/{lens[len(lens) // 2]}/{lens[-1]}')
print('PROBLEMS', problems)
print('KRV QUOTES', len(quoted), quoted[:10])
print('FLAGS', len(flags))
for f in flags:
    print('  ', f)

if write and not problems and not quoted:
    # 번역 담당이 '데이터 오류'로 표시한 항목(다른 구절 내용이 붙은 경우 등)은 주석에서 뺀다
    # 표기 규칙을 정하기 전 묶음에서 나온 데이터 오류 (다른 구절 내용·중복 배정)
    # + 본문과 관련이 약하고 비정통 주장만 담긴 항목(고전 12:1, 테르툴리아누스 몬타누스파 시기)
    KNOWN_DATA_ERRORS = {'matthew/14/32', 'matthew/14/35-36', 'matthew/28/20', '1corinthians/12/1'}
    bad = {k for _, k, note in flags if note.startswith('데이터 오류')} | KNOWN_DATA_ERRORS
    flags = [f for f in flags if f[1] not in KNOWN_DATA_ERRORS]
    # 그 밖의 표시는 화면에 '편집 주'로 함께 보여 준다
    notes = {k: note for _, k, note in flags if not note.startswith('데이터 오류')}
    # 검토 중 직접 단 편집 주
    notes.update({
        'luke/14/23': "아우구스티누스는 '강권하여 데려오라'를 이단에 대한 강제의 근거로 읽었다. "
                      "이 해석은 이후 종교적 강제와 박해를 정당화하는 데 쓰였으며, 오늘날 교회는 대부분 받아들이지 않는다.",
    })
    by_file = collections.defaultdict(dict)
    for k, v in merged.items():
        book, ch, vkey = k.split('/')
        by_file[(book, ch)][vkey] = v
    for k in bad:
        book, ch, vkey = k.split('/')
        by_file[(book, ch)].setdefault(vkey, None)
    skipped = removed = 0
    for (book, ch), ko in by_file.items():
        p = COMMENTARY / book / f'{ch}.json'
        if not p.exists():
            skipped += len(ko)
            continue
        j = json.load(open(p, encoding='utf-8'))
        current = j.get('korean_verses', {})
        for vkey, text in ko.items():
            if f'{book}/{ch}/{vkey}' in bad:
                for field in ('verses', 'attributions', 'korean_verses'):
                    j.get(field, {}).pop(vkey, None)
                current.pop(vkey, None)
                removed += 1
            elif vkey in j['verses']:      # 빌더에서 빠진 항목(중복·없는 절)의 번역은 건너뜀
                current[vkey] = text
                note = notes.get(f'{book}/{ch}/{vkey}')
                if note:
                    j.setdefault('notes', {})[vkey] = note
            else:
                skipped += 1
        j['korean_verses'] = current
        with open(p, 'w', encoding='utf-8', newline='\n') as f:
            json.dump(j, f, ensure_ascii=False, separators=(',', ':'))
    print('WROTE', len(by_file), 'chapter files; removed data errors', removed, '; skipped', skipped)
