"""귀스타브 도레 성경 판화(1866, 공개 도메인)를 장·절에 이어 assets/data/illustrations.json을 만든다.

원본 목록: 영어 위키백과 'Gustave Doré's illustrations for La Grande Bible de Tours' 표 (241점)
이미지: 위키미디어 공용(Commons) 파일. 라이선스가 Public domain / No restrictions 인 것만 (CC 표시 1점 뺌).
외경(마카베오·토빗·유딧 등 20점)과 파일 없는 1점은 뺌 → 219점.
앱은 그림을 내려받아 넣지 않고 Commons 썸네일 주소로 불러온다 (용량 때문).
img는 960px 썸네일. 앱은 목록에선 '330px-'로 바꿔 작은 그림을 쓴다 (Commons 표준 폭).
dore_items_raw.json = 표를 읽어 Commons API로 확인한 결과 (2026-12-12), dore_ko.json = 한글 제목.
"""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
raw = json.load(open(os.path.join(HERE, 'dore_items_raw.json'), encoding='utf-8'))
ko = json.load(open(os.path.join(HERE, 'dore_ko.json'), encoding='utf-8'))
FIX = {144: ('esther', 5, 1, 2)}  # 그리스어 덧붙임(15:6) → 개역 에스더 5:1–2
out = []
for x in raw:
    if x.get('lic') not in ('Public domain', 'No restrictions'):
        continue
    n = x['n']
    book, ch, v1, v2 = FIX.get(n, (x['book'], x['ch'], x['v1'], x.get('v2')))
    img = x['thumb'].split('?')[0].replace('https://thumb.wikimedia.org/', 'https://upload.wikimedia.org/')
    it = {'n': n, 'ko': ko[str(n)], 'en': x['title_en'].split('" / ')[0], 'book': book, 'ch': ch, 'v1': v1,
          'img': img, 'w': x['w'], 'h': x['h'], 'page': x['page']}
    if v2:
        it['v2'] = v2
    out.append(it)
out.sort(key=lambda i: i['n'])
data = {'source': 'Gustave Doré, La Grande Bible de Tours (1866) — public domain, via Wikimedia Commons', 'items': out}
p = os.path.join(ROOT, 'assets', 'data', 'illustrations.json')
json.dump(data, open(p, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print(len(out), 'illustrations ->', p)
