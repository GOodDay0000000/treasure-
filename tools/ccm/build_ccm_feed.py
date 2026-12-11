"""찬양팀 채널의 새 영상을 모아 ccm_feed.json을 만든다 (GitHub Actions가 매일 돌림).

- 출처: 유튜브가 공식으로 주는 채널 RSS (채널마다 최신 15개). API 키·가입 없음.
- 거르기: 예배 실황 전체(목요예배·화요모임·스트리밍), 쇼츠, 짧은 잡담 영상, 앱 안 재생(임베드)을 막은 영상.
- 말씀 잇기: 제목·설명에 적힌 성경 구절(예: '이사야 40:31', '시편 23편', '사 40:31')을 찾아 refs로.
- 쌓기: 지난 파일을 읽어 예전 곡도 남긴다 (RSS는 15개뿐이라). 최대 MAX_ITEMS.
- 영상·음원은 내려받지 않는다. 영상 id와 제목만 — 앱은 유튜브 공식 임베드 플레이어로 튼다.

실행: python tools/ccm/build_ccm_feed.py [이전파일] [출력파일]
"""
import datetime as dt
import json
import os
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))

# 찬양팀 (2026-12-11 사용자와 정함). id는 채널 페이지에서 확인.
CHANNELS = [
    {'team': '마커스워십', 'id': 'UCrnxDS-QclED-ej-MFxr8tA'},
    {'team': '어노인팅', 'id': 'UCqZ6R9Js2HG-6ZNP71soeUg'},
    {'team': '제이어스', 'id': 'UCvD9bnpjlzv2gVA_cQ1ESNg'},
    {'team': '위러브', 'id': 'UCP7ZxuXP4w6TODC_np5Q_IA'},
    {'team': '예수전도단', 'id': 'UCn5qdSP9lz6BIl4bPwM41qg'},
]
MAX_ITEMS = 800
UA = {'User-Agent': 'Mozilla/5.0 (treasure-bible-app ccm feed)'}
NS = {'a': 'http://www.w3.org/2005/Atom', 'm': 'http://search.yahoo.com/mrss/',
      'yt': 'http://www.youtube.com/xml/schemas/2015'}

# 노래 한 곡이 아닌 것: 예배 실황 전체, 스트리밍, 아웃리치, 공지
SKIP_TITLE = re.compile(
    r'목요예배|화요모임|스트리밍|STREAMING|Outreach|아웃리치|full\s*ver|풀버전|예배\s*실황|공지|모집|오디션|'
    r'TALK|토크|질문\s*카드|D-\d+|전곡|연속\s*듣기|1\s*시간|playlist|플리|vlog|브이로그|광고|출시|이벤트',
    re.I)


def get(url, timeout=20):
    req = urllib.request.Request(url, headers=UA)
    return urllib.request.urlopen(req, timeout=timeout).read()


# ── 성경 이름 (앱 book_select_page.dart의 목록에서 읽음) ─────────────────
def load_books():
    src = open(os.path.join(ROOT, 'lib', 'pages', 'book_select_page.dart'), encoding='utf-8').read()
    books = []
    for m in re.finditer(r"\{'key':'(\w+)',\s*'name':'([^']+)',\s*'abbr':'([^']+)',\s*'chapters':(\d+)\}", src):
        books.append({'key': m.group(1), 'name': m.group(2), 'abbr': m.group(3), 'chapters': int(m.group(4))})
    assert len(books) == 66, len(books)
    return books


BOOKS = load_books()
EXTRA = {'psalms': ['시'], 'song_of_solomon': ['아가서'], 'revelation': ['요한계시록', '계시록']}


def _ref_regex():
    full, abbr = {}, {}
    for b in BOOKS:
        full[b['name']] = b
        abbr[b['abbr']] = b
        for e in EXTRA.get(b['key'], []):
            full[e] = b
    names = sorted(full, key=len, reverse=True)
    abbrs = sorted(abbr, key=len, reverse=True)
    # 풀네임: '시편 23편', '이사야 40장 31절', '이사야 40:31', '요한복음 3:16-18'
    rf = re.compile(r'(' + '|'.join(map(re.escape, names)) + r')\s*(\d{1,3})\s*(?:[:：]\s*(\d{1,3})(?:\s*[-~–]\s*(\d{1,3}))?|(?:편|장)(?:\s*(\d{1,3})\s*절(?:\s*[-~–]\s*(\d{1,3})\s*절?)?)?)')
    # 약어는 반드시 장:절 꼴만 ('사 40:31') — 한 글자 약어가 낱말과 헷갈리지 않게
    ra = re.compile(r'(?<![가-힣])(' + '|'.join(map(re.escape, abbrs)) + r')\s?(\d{1,3})[:：](\d{1,3})(?:\s*[-~–]\s*(\d{1,3}))?')
    return rf, ra, full, abbr


RF, RA, FULL, ABBR = _ref_regex()


def find_refs(text):
    out = []
    for m in RF.finditer(text):
        b = FULL[m.group(1)]
        ch = int(m.group(2))
        v1 = m.group(3) or m.group(5)
        v2 = m.group(4) or m.group(6)
        out.append((b, ch, v1, v2))
    for m in RA.finditer(text):
        out.append((ABBR[m.group(1)], int(m.group(2)), m.group(3), m.group(4)))
    refs, seen = [], set()
    for b, ch, v1, v2 in out:
        if not 1 <= ch <= b['chapters']:
            continue
        r = {'book': b['key'], 'ch': ch}
        if v1:
            r['v1'] = int(v1)
            if v2 and int(v2) >= int(v1):
                r['v2'] = int(v2)
        key = (r['book'], r['ch'])
        if key in seen:
            # 같은 장이 또 나오면 절이 있는 쪽을 남긴다
            if 'v1' in r:
                refs = [x for x in refs if (x['book'], x['ch']) != key or 'v1' in x] + [r]
            continue
        seen.add(key)
        refs.append(r)
    return refs[:6]


def clean_title(t, team):
    t = unicodedata.normalize('NFKC', t).split('|')[0]
    t = re.sub(r'\s*[-–]\s*(마커스워십|마커스|MARKERS|어노인팅|ANOINTING|제이어스|J-US|위러브|WELOVE|예수전도단|YWAM).*$', '', t, flags=re.I)
    t = re.sub(r'\[(KOR|ENG)[^\]]*\]', '', t)
    t = re.sub(r'\s+', ' ', t).strip(' -/')
    return t or team


def embed_info(vid):
    """임베드 허용이면 (가로, 세로), 막혀 있으면 None. 세로가 더 길면 쇼츠."""
    try:
        o = json.loads(get(f'https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={vid}&format=json'))
        return o.get('width') or 0, o.get('height') or 0
    except urllib.error.HTTPError:
        return None
    except Exception:
        return 'retry'


def main():
    prev_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'assets', 'data', 'ccm_feed.json')
    out_path = sys.argv[2] if len(sys.argv) > 2 else prev_path
    try:
        prev = json.load(open(prev_path, encoding='utf-8'))
    except Exception:
        prev = {'items': [], 'rejected': []}
    items = {i['id']: i for i in prev.get('items', [])}
    rejected = set(prev.get('rejected', []))
    added = 0
    for c in CHANNELS:
        try:
            root = ET.fromstring(get(f'https://www.youtube.com/feeds/videos.xml?channel_id={c["id"]}'))
        except Exception as e:
            print('feed failed', c['team'], e)
            continue
        for e in root.findall('a:entry', NS):
            vid = e.find('yt:videoId', NS).text
            if vid in items or vid in rejected:
                continue
            title = e.find('a:title', NS).text or ''
            desc = e.find('m:group/m:description', NS).text or ''
            if title.lstrip().startswith('#') or SKIP_TITLE.search(title) or len(desc) < 60:
                rejected.add(vid)
                continue
            info = embed_info(vid)
            if info == 'retry':
                continue
            if info is None or (info[1] > info[0]):  # 임베드 막힘 · 쇼츠
                rejected.add(vid)
                continue
            items[vid] = {
                'id': vid,
                'title': clean_title(title, c['team']),
                'team': c['team'],
                'published': e.find('a:published', NS).text[:10],
                'refs': find_refs(title + '\n' + desc),
            }
            added += 1
            time.sleep(0.3)
    ordered = sorted(items.values(), key=lambda i: i['published'], reverse=True)[:MAX_ITEMS]
    data = {
        'updated': dt.datetime.now(dt.timezone.utc).strftime('%Y-%m-%dT%H:%MZ'),
        'teams': [c['team'] for c in CHANNELS],
        'items': ordered,
        'rejected': sorted(rejected)[-3000:],
    }
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    json.dump(data, open(out_path, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    linked = sum(1 for i in ordered if i['refs'])
    print(f'added {added}, total {len(ordered)}, with bible refs {linked}')


if __name__ == '__main__':
    main()
