"""찬양팀 채널의 새 영상을 모아 ccm_feed.json을 만든다 (GitHub Actions가 매일 돌림).

- 출처: 유튜브가 공식으로 주는 채널 RSS (채널마다 최신 15개). API 키·가입 없음.
- 거르기: 예배 실황 전체(목요예배·화요모임·스트리밍), 쇼츠, 짧은 잡담 영상, 앱 안 재생(임베드)을 막은 영상.
- 말씀 잇기: 제목·설명에 적힌 성경 구절(예: '이사야 40:31', '시편 23편', '사 40:31')을 찾아 refs로.
- 쌓기: 지난 파일을 읽어 예전 곡도 남긴다 (RSS는 15개뿐이라). 최대 MAX_ITEMS.
- 영상·음원은 내려받지 않는다. 영상 id와 제목만 — 앱은 유튜브 공식 임베드 플레이어로 튼다.

실행: python tools/ccm/build_ccm_feed.py [이전파일] [출력파일]
      python tools/ccm/build_ccm_feed.py --recheck [파일]   (새로 받지 않고 든 곡의 구절만 다시 검사)
      python tools/ccm/test_refs.py                         (구절 찾기 시험)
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
# 풀네임의 다른 꼴. 한 글자 '시'는 여기 넣지 않는다 — '다시 3:45'·'일시 7:30'이 시편으로 읽혔다 (약어 쪽에만 둠).
EXTRA = {'songofsolomon': ['아가서'], 'revelation': ['요한계시록', '계시록']}
# 흔한 낱말이기도 한 풀네임 ('우리 아가 2:10') — 약어처럼 구절을 적은 자리인지 따진다
AMBIG_FULL = {'아가'}


def load_verse_counts():
    """개역한글 본문에서 장마다 절 수를 센다 {(책, 장): 절 수}. 없는 절을 적은 것(대개 시각)을 거르는 데 쓴다."""
    counts = {}
    for b in BOOKS:
        for ch in range(1, b['chapters'] + 1):
            path = os.path.join(ROOT, 'assets', 'bible', 'korv', b['key'], f'{ch}.json')
            counts[(b['key'], ch)] = len(json.load(open(path, encoding='utf-8')))
    return counts


_COUNTS = None


def verse_count(book, ch):
    global _COUNTS
    if _COUNTS is None:
        _COUNTS = load_verse_counts()
    return _COUNTS.get((book, ch), 0)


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
    # 앞에 한글이 붙어 있으면 다른 낱말의 꼬리다 ('장미가 3편'은 미가가 아님)
    rf = re.compile(r'(?<![가-힣])(' + '|'.join(map(re.escape, names)) + r')\s*(\d{1,3})\s*(?:[:：]\s*(\d{1,3})(?:\s*[-~–]\s*(\d{1,3}))?|(?:편|장)(?:\s*(\d{1,3})\s*절(?:\s*[-~–]\s*(\d{1,3})\s*절?)?)?)')
    # 약어는 반드시 장:절 꼴만 ('사 40:31') — 한 글자 약어가 낱말과 헷갈리지 않게
    ra = re.compile(r'(?<![가-힣A-Za-z0-9])(' + '|'.join(map(re.escape, abbrs)) + r')\s?(\d{1,3})[:：](\d{1,3})(?:\s*[-~–]\s*(\d{1,3}))?')
    return rf, ra, full, abbr


RF, RA, FULL, ABBR = _ref_regex()

# 장:절 바로 뒤에 이것이 오면 시각·길이다 ('7:30 PM', '1:23:45', '3:30분', '7:30부터')
_AFTER_TIME = re.compile(r'\d|[:：]\s*\d|\s*(?:AM|PM|a\.m|p\.m|분|초|부터|까지)', re.I)
# 약어가 든 줄에 이런 말이 있으면 모임 시각·곡 길이 안내일 수 있어 그 줄의 약어는 버린다
_TIME_LINE = re.compile(
    r'오전|오후|매주|주일|[월화수목금토일]요일|일시|길이|집회|모임|예배|장소|러닝|재생|'
    r'\bAM\b|\bPM\b|a\.m|p\.m|MR|Inst', re.I)
# 괄호 안에 적은 약어('(시 90:14)')가 아니면 이런 말이 있는 줄도 버린다 (가사에도 나오는 말이라 괄호 안은 봐줌)
_TIME_LINE_SOFT = re.compile(r'저녁|아침|새벽|시간')
# 약어 앞말이 이런 낱말이면 구절을 적은 자리로 본다 ('말씀 사 40:31')
# 요일·흔한 낱말과 글자가 같은 약어
EVERYDAY = {'수', '약', '나', '시', '단', '막', '전', '말', '아', '미'}
_CUE = re.compile(r'(?:말씀|본문|성경|구절|묵상)\S{0,2}$')


def _cited(line_before, prev_end_here):
    """약어(와 헷갈리는 이름) 앞자리가 구절을 적는 자리인가: 줄 처음 · 괄호나 문장 부호 뒤 · 바로 앞 구절에 이어서 · '말씀' 같은 말 뒤."""
    t = line_before.rstrip()
    if not t or prev_end_here:
        return True
    if _CUE.search(t):
        return True
    last = t[-1]
    return not (last.isalnum() or '가' <= last <= '힣')


def find_refs(text):
    """제목·설명에서 성경 구절을 찾는다. 뚜렷하게 적힌 것만 — 애매하면 버린다 (잘못 이어진 곡이 그 장에 뜨는 것보다 낫다)."""
    found = []  # (자리, 끝, 책, 장, v1, v2, 자리를 따질 것인가(약어·헷갈리는 이름), 장:절 꼴인가)
    for m in RF.finditer(text):
        colon = m.group(3) is not None
        found.append((m.start(), m.end(), FULL[m.group(1)], m.group(2),
                      m.group(3) or m.group(5), m.group(4) or m.group(6),
                      m.group(1) in AMBIG_FULL, colon))
    for m in RA.finditer(text):
        found.append((m.start(), m.end(), ABBR[m.group(1)], m.group(2), m.group(3), m.group(4),
                      'everyday' if m.group(1) in EVERYDAY else True, True))
    found.sort(key=lambda f: f[0])
    refs, prev_end = [], -1
    for start, end, b, ch, v1, v2, strict, colon in found:
        if start < prev_end:  # 앞에서 받은 구절과 겹침
            continue
        if any(n and len(n) > 1 and n[0] == '0' for n in (ch, v1, v2)):  # '07:05' 같은 시각
            continue
        if colon and _AFTER_TIME.match(text, end):
            continue
        if strict:
            ls = text.rfind('\n', 0, start) + 1
            le = text.find('\n', end)
            line = text[ls:le if le >= 0 else len(text)]
            rest = line[:start - ls] + ' ' + line[end - ls:]
            if _TIME_LINE.search(rest):
                continue
            if _TIME_LINE_SOFT.search(rest) and text[ls:start].rstrip()[-1:] not in tuple('([{<「『'):
                continue
            between = text[prev_end:start] if prev_end >= ls else None
            follows = between is not None and re.fullmatch(r'[\s,·/;&]*', between) is not None
            if not _cited(text[ls:start], follows):
                continue
            # 요일·흔한 낱말과 같은 약어(수·약·나…)가 줄 맨 앞에 홀로 있으면 '수 7:20'(수요일 7시 20분)과 가릴 수 없다:
            # 같은 줄 뒤에 한글 글이 이어지고('시 23:1 여호와는 …') 앞뒤 줄이 시각 안내가 아닐 때만 받는다
            if strict == 'everyday' and not text[ls:start].strip() and not follows:
                after = line[end - ls:]
                ps = text.rfind('\n', 0, max(ls - 1, 0)) + 1
                ne = text.find('\n', le + 1) if le >= 0 else -1
                around = text[ps:ls] + ' ' + (text[le:ne if ne >= 0 else len(text)] if le >= 0 else '')
                if not re.search(r'[가-힣]{2,}', after) or _TIME_LINE.search(around):
                    continue
        ch = int(ch)
        if not 1 <= ch <= b['chapters']:
            continue
        r = {'book': b['key'], 'ch': ch}
        if v1:
            r['v1'] = int(v1)
            if v2 and int(v2) != int(v1):
                r['v2'] = int(v2)
        if not valid_ref(r):
            continue
        prev_end = end
        refs.append(r)
    # 같은 구절은 한 번만. 같은 장이 절과 함께도 나오면 장만 적힌 쪽은 뺀다.
    out, seen = [], set()
    versed = {(r['book'], r['ch']) for r in refs if 'v1' in r}
    for r in refs:
        key = (r['book'], r['ch'], r.get('v1'), r.get('v2'))
        if key in seen or ('v1' not in r and (r['book'], r['ch']) in versed):
            continue
        seen.add(key)
        out.append(r)
    return out[:6]


def valid_ref(r):
    """그 책·장·절이 개역한글에 실제로 있는가. 하나라도 어긋나면 통째로 버린다."""
    try:
        book, ch = r['book'], r['ch']
        n = verse_count(book, ch)
        if n <= 0:
            return False
        v1, v2 = r.get('v1'), r.get('v2')
        if v1 is None:
            return v2 is None
        if not 1 <= v1 <= n:
            return False
        return v2 is None or v1 <= v2 <= n
    except Exception:
        return False


def recheck(items):
    """이미 든 곡의 refs를 다시 검사한다. 설명 글은 파일에 남기지 않으므로 새로 찾지는 않고,
    적혀 있는 구절이 실제로 있는 장·절인지와 겹침만 본다 (옛 규칙이 잘못 이은 것이 실제 있는 절이면 가려낼 수 없다).
    바뀐 곡의 (id, 예전, 새) 목록을 돌려준다."""
    changed = []
    for it in items:
        old = it.get('refs') or []
        new, seen = [], set()
        for r in old:
            if not isinstance(r, dict) or not valid_ref(r):
                continue
            key = (r['book'], r['ch'], r.get('v1'), r.get('v2'))
            if key in seen:
                continue
            seen.add(key)
            new.append(r)
        versed = {(r['book'], r['ch']) for r in new if 'v1' in r}
        new = [r for r in new if 'v1' in r or (r['book'], r['ch']) not in versed][:6]
        if new != old:
            changed.append((it.get('id'), old, new))
            it['refs'] = new
    return changed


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


def recheck_file(path):
    """새 영상을 받지 않고 파일에 든 곡의 refs만 다시 검사해 고쳐 쓴다."""
    data = json.load(open(path, encoding='utf-8'))
    changed = recheck(data.get('items', []))
    for vid, old, new in changed:
        print('refs fixed', vid, old, '->', new)
    if changed:
        json.dump(data, open(path, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
    print(f'rechecked {len(data.get("items", []))}, changed {len(changed)}')


def main():
    if len(sys.argv) > 1 and sys.argv[1] == '--recheck':
        recheck_file(sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, 'assets', 'data', 'ccm_feed.json'))
        return
    prev_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'assets', 'data', 'ccm_feed.json')
    out_path = sys.argv[2] if len(sys.argv) > 2 else prev_path
    try:
        prev = json.load(open(prev_path, encoding='utf-8'))
    except Exception:
        prev = {'items': [], 'rejected': []}
    items = {i['id']: i for i in prev.get('items', [])}
    # 예전 규칙으로 잘못 이어진 것(없는 절 등)이 남아 있지 않게 매번 다시 검사
    for vid, old, new in recheck(list(items.values())):
        print('refs fixed', vid, old, '->', new)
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
