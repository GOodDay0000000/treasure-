# -*- coding: utf-8 -*-
"""지도의 길 만들기 → assets/data/map_routes.json

  python tools/map/build_routes.py

근거는 사도행전 본문뿐이다.
  - 들른 곳은 본문에 이름이 나오는 순서 그대로, 곳마다 그 이름이 나오는 절을 단다.
  - 지도(map_places.json)에 있는 곳만 잇는다. 본문에 나오지만 지도에 없는 곳(사모드라게·아볼로니아·
    미둘레네·기오·사모·고스·로도·바다라·가우다 등)과 넓은 땅 이름(갈라디아·브루기아·마게도냐·헬라)은 뺀다.
  - 선은 곳을 순서대로 이은 것일 뿐, 실제로 다닌 길의 모양이 아니다 (앱이 점선으로 그리고 그렇게 알린다).
  - '1차·2차·3차 전도 여행'은 널리 쓰는 구분 이름이다. 본문에 있는 말은 아니다.
검사: 곳이 지도에 있는지, 그 절 본문(개역한글)에 그 이름이 실제로 있는지.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ACTS = ROOT / 'assets' / 'bible' / 'korv' / 'acts'
PLACES = ROOT / 'assets' / 'data' / 'map_places.json'
OUT = ROOT / 'assets' / 'data' / 'map_routes.json'

# (곳 이름, 사도행전 장:절[, 본문에서 찾을 말])
ROUTES = [
    ('paul1', '바울의 1차 전도 여행', '행 13:1–14:28', [
        ('안디옥', '13:1'), ('실루기아', '13:4'), ('살라미', '13:5'), ('바보', '13:6'),
        ('버가', '13:13'), ('비시디아 안디옥', '13:14', '비시디아 안디옥'), ('이고니온', '13:51'),
        ('루스드라', '14:6'), ('더베', '14:20'),
        ('루스드라', '14:21'), ('이고니온', '14:21'), ('비시디아 안디옥', '14:21', '안디옥'),
        ('버가', '14:25'), ('앗달리아', '14:25'), ('안디옥', '14:26'),
    ]),
    ('paul2', '바울의 2차 전도 여행', '행 15:36–18:22', [
        ('안디옥', '15:35'), ('더베', '16:1'), ('루스드라', '16:1'), ('드로아', '16:8'),
        ('네압볼리', '16:11'), ('빌립보', '16:12'), ('암비볼리', '17:1'), ('데살로니가', '17:1'),
        ('베뢰아', '17:10'), ('아덴', '17:15'), ('고린도', '18:1'), ('겐그레아', '18:18'),
        ('에베소', '18:19'), ('가이사랴', '18:22'), ('안디옥', '18:22'),
    ]),
    ('paul3', '바울의 3차 전도 여행', '행 18:23–21:17', [
        ('안디옥', '18:22'), ('에베소', '19:1'), ('빌립보', '20:6'), ('드로아', '20:6'),
        ('앗소', '20:13'), ('밀레도', '20:15'), ('두로', '21:3'), ('돌레마이', '21:7'),
        ('가이사랴', '21:8'), ('예루살렘', '21:17'),
    ]),
    ('rome', '로마로 가는 길', '행 27:1–28:16', [
        ('가이사랴', '25:4'), ('시돈', '27:3'), ('무라', '27:5'), ('미항', '27:8'),
        ('멜리데', '28:1'), ('수라구사', '28:12'), ('레기온', '28:13'), ('보디올', '28:13'),
        ('로마', '28:16'),
    ]),
]

_ch = {}


def verse(ref):
    c, v = ref.split(':')
    if c not in _ch:
        _ch[c] = json.loads((ACTS / f'{c}.json').read_text(encoding='utf-8'))
    i = int(v) - 1
    return _ch[c][i] if 0 <= i < len(_ch[c]) else ''


def main():
    known = {p['name'] for p in json.loads(PLACES.read_text(encoding='utf-8'))['places']}
    problems, out = [], []
    for rid, name, span, stops in ROUTES:
        row = []
        for s in stops:
            place, ref = s[0], s[1]
            find = s[2] if len(s) > 2 else place
            if place not in known:
                problems.append(f'{name}: 지도에 없는 곳 {place}')
            if find not in verse(ref):
                problems.append(f'{name}: 행 {ref}에 "{find}" 없음 — {verse(ref)[:40]}')
            row.append({'place': place, 'ref': f'acts:{ref}'})
        out.append({'id': rid, 'name': name, 'range': span, 'stops': row})
    for p in problems:
        print('  !', p)
    if problems:
        return 1
    OUT.write_text(json.dumps({
        'source': '사도행전 본문에 나오는 순서 (개역한글). 지도에 있는 곳만 이음. 선은 실제 길 모양이 아님',
        'routes': out,
    }, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    print(f'길 {len(out)} · 들른 곳 {sum(len(r["stops"]) for r in out)}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
