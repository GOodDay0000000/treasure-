"""
원어 사전(assets/data/{greek,hebrew}_dict.json)의 잘못 붙은 자료를 바로잡는다.
여러 번 돌려도 결과가 같다. tools/enrich_dict.py 끝에서도 불러 쓴다.

헬라어 — 한 번호에 한글 항목이 둘(sub a/b/c)인 179개 번호
  한글 사전은 넓힌 번호(32a 앙겔로스 · 32b 앙고스)를 쓰는데, enrich_dict.py가 번호만 보고
  두 항목 모두에 Strong's 32번의 헬라어·음역·영어 뜻을 붙였다. 그래서 '앙고스 — 그릇'이
  ἄγγελος(천사) 아래에 보였다.
  → GREEK_REAL 표(한글 음역과 Strong's 음역을 하나씩 견주어 사람이 확인)에 적힌 항목만
    헬라어·영어 뜻을 가진다. 나머지 항목은 한글 음역·뜻만 남기고 헬라어·영어 뜻을 뗀다.
    진짜 헬라어 낱말·번호를 짐작해 넣지 않는다.

히브리어 — 뒤 항목이 앞 항목의 뜻에 붙어 들어간 360개 (삼켜진 번호 395개)
  "오직, 또한 … 그러나 {390} dK'a' 앜카드 요새"처럼 '{번호} 글꼴 깨진 글자 음역 뜻'이
  앞 낱말의 뜻 뒤에 붙어 있었다. → '{번호}'부터 끝까지 잘라 낸다 (깨진 글에서 새 항목을
  만들지 않는다).
  번호가 겹친 4개(4205 · 5023 · 5699 · 6842)는 Strong's 뜻과 맞지 않는 쪽을 뺀다.

뗀 것·자른 것·뺀 것은 모두 tools/dict/removed_for_review.json 에 적어 사람이 볼 수 있게 한다.

실행: python tools/dict/fix_dict.py
"""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
ASSETS = ROOT / 'assets' / 'data'
REVIEW = pathlib.Path(__file__).resolve().parent / 'removed_for_review.json'

# 번호 → 그 Strong's 낱말이 맞는 항목의 sub. (한글 음역 ↔ Strong's 음역·뜻을 하나씩 확인)
GREEK_REAL = {
    19: 'b', 31: 'a', 32: 'a', 96: 'b', 120: 'b', 159: 'a', 198: 'b', 218: 'b',
    237: 'a', 256: 'b', 292: 'a', 293: 'b', 299: 'b', 311: 'a', 352: 'b', 415: 'a',
    537: 'a', 586: 'b', 690: 'b', 721: 'b', 733: 'a', 849: 'b', 850: 'b', 862: 'a',
    879: 'a', 956: 'b', 961: 'a', 1061: 'b', 1079: 'a', 1160: 'a', 1175: 'a', 1178: 'b',
    1189: 'a', 1190: 'b', 1245: 'b', 1306: 'a', 1315: 'a', 1327: 'b', 1357: 'b', 1365: 'b',
    1381: 'a', 1422: 'b', 1426: 'b', 1457: 'a', 1461: 'b', 1490: 'b', 1491: 'b', 1513: 'b',
    1535: 'a', 1544: 'b', 1567: 'a', 1569: 'a', 1600: 'b', 1601: 'b', 1632: 'a', 1648: 'a',
    1649: 'b', 1701: 'b', 1705: 'a', 1729: 'b', 1746: 'a', 1752: 'a', 1753: 'b', 1759: 'a',
    1775: 'b', 1858: 'b', 1884: 'b', 1885: 'a', 1897: 'b', 1898: 'a', 1946: 'b', 1952: 'a',
    1980: 'a', 1986: 'a', 1988: 'b', 2104: 'b', 2115: 'a', 2138: 'b', 2146: 'a', 2189: 'b',
    2205: 'b', 2269: 'a', 2280: 'b', 2312: 'a', 2350: 'b', 2410: 'a', 2475: 'a', 2489: 'b',
    2492: 'a', 2493: 'b', 2502: 'b', 2526: 'a', 2531: 'a', 2599: 'a', 2608: 'a', 2613: 'a',
    2616: 'a', 2617: 'b', 2634: 'b', 2721: 'b', 2725: 'a', 2733: 'a', 2746: 'a', 2778: 'b',
    2796: 'a', 2855: 'a', 2874: 'a', 2878: 'a', 2931: 'b', 2943: 'b', 2979: 'b', 3025: 'b',
    3102: 'a', 3103: 'c', 3303: 'a', 3346: 'a', 3380: 'b', 3457: 'a', 3483: 'a', 3501: 'b',
    3556: 'a', 3587: 'a', 3609: 'b', 3610: 'b', 3620: 'a', 3639: 'b', 3640: 'b', 3643: 'a',
    3655: 'a', 3658: 'a', 3836: 'b', 3850: 'b', 3869: 'b', 3918: 'b', 3925: 'b', 3970: 'b',
    4007: 'a', 4015: 'b', 4092: 'b', 4239: 'b', 4263: 'b', 4275: 'a', 4291: 'b', 4310: 'a',
    4319: 'a', 4346: 'b', 4407: 'a', 4416: 'a', 4501: 'b', 4507: 'b', 4588: 'a', 4618: 'b',
    4619: 'b', 4714: 'b', 4742: 'b', 4773: 'a', 4832: 'b', 4844: 'a', 4851: 'a', 4871: 'a',
    4902: 'b', 4924: 'b', 5012: 'a', 5065: 'a', 5066: 'b', 5067: 'a', 5068: 'b', 5102: 'b',
    5144: 'b', 5179: 'b', 5238: 'a', 5239: 'b', 5244: 'a', 5275: 'b', 5307: 'b', 5315: 'a',
    5529: 'a', 5577: 'a', 5621: 'b',
}

# 음역과 뜻이 한 칸에 붙거나 글꼴 깨진 글자가 섞인 항목 (글자를 새로 짓지 않고 자리만 나눔).
# (번호, sub): (고치기 전 음역, 고치기 전 뜻) → (음역, 뜻)
GREEK_TEXT = {
    (1490, 'b'): (('dej', 'mhv 에이 데 메 그렇게 하면, 그리하지'),
                  ('에이 데 메', '그렇게 하면, 그리하지')),
    (1946, 'b'): (('에피쿠레이오스에비구레오파사람', ''),
                  ('에피쿠레이오스', '에비구레오파사람')),
    (3836, 'a'): (('판타케어디서나,', '각처에, 도처에'),
                  ('판타케', '어디서나, 각처에, 도처에')),
    (3836, 'b'): (('나판타코덴', '사방에서'),
                  ('판타코덴', '사방에서')),
    (4346, 'b'): (('', '프로스클리시스 경향, 편벽된'),
                  ('프로스클리시스', '경향, 편벽된')),
}

GREEK_FIELDS = ('greek', 'transliteration', 'strongsDef', 'kjvDef')

# 번호가 겹친 히브리어 항목 가운데 뺄 것: (번호, 음역, 뜻) → 까닭
HEBREW_DROP = {
    (4205, '마지아흐', '허리띠'):
        'H4205 mâzôwr(붕대·상처)가 아님. 음역은 mâzîyach(없는 번호 4206)로 보임 — 확인 필요',
    (5023, '네비즈바', '잠자다, 꾸벅꾸벅 졸다'):
        'H5023 nᵉbizbâh(상급)가 아님. 어느 번호인지 이 자료만으로는 알 수 없음',
    (5699, '아갈라', '송아지, 암소'):
        'H5699 ʻăgâlâh(수레)가 아님. 뜻은 없는 번호 5697(암송아지)로 보임 — 확인 필요',
    (6842, '체피르', '숫염소'):
        'H6842 tsâphîyr와 음역이 다름. 없는 번호 6841(아람어 숫염소)로 보임 — 확인 필요',
}

# H1455만 여는 괄호 없이 '1456} …' 꼴이라 '{'는 없어도 되게 한다
FUSED = re.compile(r'\s*\{?\d+\}.*$', re.S)


def _load(name):
    with open(ASSETS / name, encoding='utf-8') as f:
        return json.load(f)


def _save(name, data):
    with open(ASSETS / name, 'w', encoding='utf-8', newline='') as f:
        json.dump(data, f, ensure_ascii=False, separators=(',', ':'))


def fix_greek(entries, review):
    """sub 항목 가운데 Strong's 낱말이 아닌 쪽에서 헬라어·영어 뜻을 뗀다."""
    count = {}
    for e in entries:
        count[e['id']] = count.get(e['id'], 0) + 1
    real = {(e['id'], e.get('sub')): e for e in entries}
    stripped = repaired = 0
    for e in entries:
        key = (e['id'], e.get('sub'))
        fix = GREEK_TEXT.get(key)
        if fix and (e.get('pronunciation', ''), e.get('meaning', '')) == fix[0]:
            review['greek_text_repaired'][f'G{key[0]}{key[1]}'] = {
                'before': {'pronunciation': fix[0][0], 'meaning': fix[0][1]},
                'after': {'pronunciation': fix[1][0], 'meaning': fix[1][1]},
            }
            e['pronunciation'], e['meaning'] = fix[1]
            repaired += 1
    for e in entries:
        if count[e['id']] < 2:
            continue
        if e['id'] not in GREEK_REAL:
            # 표에 없는 겹친 번호는 어느 쪽이 맞는지 모른다 → 사람이 표에 적을 때까지 멈춤
            raise SystemExit(f'G{e["id"]}: 번호가 겹치는데 GREEK_REAL 표에 없어요')
        if e.get('sub') == GREEK_REAL[e['id']]:
            continue
        if not any(k in e for k in GREEK_FIELDS):
            continue
        host = real[(e['id'], GREEK_REAL[e['id']])]
        review['greek_fields_removed'][f'G{e["id"]}{e.get("sub") or ""}'] = {
            'pronunciation': e.get('pronunciation', ''),
            'meaning': e.get('meaning', ''),
            'was_shown_as': {k: e[k] for k in GREEK_FIELDS if k in e},
            'real_entry': f'G{host["id"]}{host.get("sub") or ""} {host.get("pronunciation", "")}',
        }
        for k in GREEK_FIELDS:
            e.pop(k, None)
        stripped += 1
    # 키 순서를 다른 항목과 같게 (음역 → 뜻)
    order = ('id', 'sub', 'pronunciation', 'meaning', 'greek',
             'transliteration', 'strongsDef', 'kjvDef')
    out = [{k: e[k] for k in order if k in e and e[k] != ''} for e in entries]
    return out, stripped, repaired


def fix_hebrew(entries, review):
    """뜻 뒤에 붙어 들어간 뒤 항목을 잘라 내고, 번호가 겹친 잘못된 항목을 뺀다."""
    cut = dropped = 0
    out = []
    for e in entries:
        key = (e['id'], e.get('pronunciation', ''), e.get('meaning', ''))
        if key in HEBREW_DROP:
            review['hebrew_duplicates_dropped'][f'H{e["id"]} {key[1]}'] = {
                'pronunciation': key[1], 'meaning': key[2],
                'was_shown_as': {k: e[k] for k in ('hebrew', 'transliteration', 'strongsDef') if k in e},
                'why': HEBREW_DROP[key],
            }
            dropped += 1
            continue
        m = FUSED.search(e.get('meaning', ''))
        if m:
            review['hebrew_fused_text_removed'][f'H{e["id"]}'] = {
                'kept': e['meaning'][:m.start()],
                'removed': e['meaning'][m.start():].strip(),
                'swallowed_numbers': [int(n) for n in re.findall(r'(\d+)\}', m.group(0))],
            }
            e['meaning'] = e['meaning'][:m.start()]
            cut += 1
        out.append(e)
    return out, cut, dropped


def main():
    review = {
        'note': '원어 사전에서 잘못 붙어 있던 것을 떼어 낸 목록 (tools/dict/fix_dict.py). '
                '사람이 보고 진짜 번호·낱말을 확인하면 다시 넣을 수 있어요. 손으로 고치지 말 것.',
        'greek_fields_removed': {},
        'greek_text_repaired': {},
        'hebrew_fused_text_removed': {},
        'hebrew_duplicates_dropped': {},
    }
    if REVIEW.exists():
        old = json.loads(REVIEW.read_text(encoding='utf-8'))
        for k in review:
            if k != 'note':
                review[k].update(old.get(k, {}))

    greek = _load('greek_dict.json')
    n_g = len(greek)
    greek, stripped, repaired = fix_greek(greek, review)
    hebrew = _load('hebrew_dict.json')
    n_h = len(hebrew)
    hebrew, cut, dropped = fix_hebrew(hebrew, review)

    if stripped or repaired:
        _save('greek_dict.json', greek)
    if cut or dropped:
        _save('hebrew_dict.json', hebrew)
    if stripped or repaired or cut or dropped or not REVIEW.exists():
        REVIEW.write_text(
            json.dumps(review, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')

    print(f'greek : {n_g} entries -> {len(greek)}, fields removed {stripped}, text repaired {repaired}')
    print(f'hebrew: {n_h} entries -> {len(hebrew)}, fused meanings cut {cut}, duplicates dropped {dropped}')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main()
