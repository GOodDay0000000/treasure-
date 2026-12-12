"""사전 요약 속 구절 표시('출 12:22', '시 51:7', '레 14:4, 6, 52')가 실제 있는 장·절인지 검사한다.

실행: python tools/bible_dictionary/check_refs.py [out_*.json 들어 있는 폴더 | 없으면 사전 전체]
권 약자는 lib/pages/book_select_page.dart 목록에서 읽는다.
"""
import glob
import json
import os
import re
import sys

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
src = open(os.path.join(ROOT, 'lib', 'pages', 'book_select_page.dart'), encoding='utf8').read()
ABBR = {a: k for k, a in re.findall(r"'key':'(\w+)'.*?'abbr':'([^']+)'", src)}
KORV = os.path.join(ROOT, 'assets', 'bible', 'korv')

_cache = {}


def verses(book, ch):
    k = (book, ch)
    if k not in _cache:
        p = os.path.join(KORV, book, f'{ch}.json')
        _cache[k] = len(json.load(open(p, encoding='utf8'))) if os.path.exists(p) else 0
    return _cache[k]


names = '|'.join(sorted(map(re.escape, ABBR), key=len, reverse=True))
# 권 약자 + 장:절 (+ 이어지는 ', 6, 52' / '–9' / '; 19:6' 같은 같은 권 꼬리)
REF = re.compile(rf'(?<![가-힣])({names})\s*(\d+):(\d+)((?:\s*[–-]\s*\d+|\s*,\s*\d+(?!:))*)')


def check(text):
    bad = []
    for m in REF.finditer(text):
        book, ch, v = ABBR[m.group(1)], int(m.group(2)), int(m.group(3))
        n = verses(book, ch)
        nums = [v] + [int(x) for x in re.findall(r'\d+', m.group(4))]
        if n == 0 or max(nums) > n:
            bad.append(m.group(0).strip())
    return bad


if len(sys.argv) > 1:
    items = []
    for p in sorted(glob.glob(os.path.join(sys.argv[1], 'out_*.json'))):
        items += [(o['id'], o['title_ko'], o['summary_ko']) for o in json.load(open(p, encoding='utf8'))]
else:
    d = json.load(open(os.path.join(ROOT, 'assets', 'data', 'bible_dictionary_ko.json'), encoding='utf8'))
    items = [(e['id'], e['title'], e['summary']) for e in d['entries']]

total = 0
for i, t, s in items:
    total += len(REF.findall(s))
    b = check(s)
    if b:
        print(i, t, b)
print('refs checked', total, 'entries', len(items))
