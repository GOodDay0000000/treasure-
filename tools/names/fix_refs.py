# -*- coding: utf-8 -*-
"""tools/names/fix_refs.py

사전 탭 인물·지명(assets/data/bible_names_ko.json)의 '나오는 곳' 구절 칩을 걸러 낸다.

  python -I tools/names/fix_refs.py            # 고쳐 씀
  python -I tools/names/fix_refs.py --check    # 바꿀 것이 남았으면 1로 끝남 (쓰지 않음)

왜 따로 있나
  build_names.dart merge 는 TIPNR 후보(cand.json, 저장소에 없음 — TIPNR 원본을 받아
  parse_tipnr.dart 로 만들어야 함)의 구절 목록을 앞에서 다섯 개 그대로 옮긴다.
  그 목록에는 (1) 같은 이름의 다른 사람·다른 곳 구절, (2) 이름 없이 칭호('가이사', '바로')만
  나오는 구절이 섞여 있다. 원본 없이도 같은 결과가 나오도록 여기서 거른다.
  build_names.dart merge --write 로 다시 만들었으면 반드시 이 스크립트를 이어서 돌린다.
  여러 번 돌려도 결과는 같다.

거르는 규칙
  1. 개역한글 본문에 그 기사의 한글 이름(title·한글 aliases)이 실제로 있는 절만 남긴다.
     (KEEP 에 적은 절은 띄어쓰기·표기만 다른 같은 이름이라 남긴다.)
  2. DROP 에 적은 절은 이름이 본문에 있어도 뺀다 — 본문을 보면 다른 사람·다른 곳이거나,
     본문만으로는 같은 사람·곳인지 알 수 없는 절. (애매하면 빼고 사람 감수로 남긴다.)
  3. ADD 에 적은 절은 더한다 — 그 이름이 본문에 글자 그대로 있는 절만.
  4. 남은 절은 성경 순서로 늘어놓는다 ('처음 나오는 곳'이라는 제목에 맞게).
  5. DROP 에 걸린 기사는 refCount(TIPNR 이 센 수 — 뺀 절과 같은 종류가 섞여 있음)를 믿을 수 없으므로
     -1(모름)로 둔다 → 화면이 '모두 n절'을 말하지 않고 '처음 나오는 곳'만 보여 준다 (칩이 전부인 것처럼 보이지 않게).
"""
import json
import sys

PATH = 'assets/data/bible_names_ko.json'

BOOKS = ('genesis exodus leviticus numbers deuteronomy joshua judges ruth 1samuel 2samuel '
         '1kings 2kings 1chronicles 2chronicles ezra nehemiah esther job psalms proverbs '
         'ecclesiastes songofsolomon isaiah jeremiah lamentations ezekiel daniel hosea joel amos '
         'obadiah jonah micah nahum habakkuk zephaniah haggai zechariah malachi matthew mark luke '
         'john acts romans 1corinthians 2corinthians galatians ephesians philippians colossians '
         '1thessalonians 2thessalonians 1timothy 2timothy titus philemon hebrews james 1peter '
         '2peter 1john 2john 3john jude revelation').split()

# 이름이 글자 그대로는 없지만 같은 이름인 절 (띄어쓰기·표기 차이)
KEEP = {
    'Great_Sea@Exo.23.31-Ezk': {
        'joshua:9:1',       # '레바논 앞 대 해변' = 대해 가
    },
    'Beth-horon_Lower@Jos.10.10-2Ch': {
        '1chronicles:7:24',  # '아래 윗 벧호론'
    },
    'Ahimaaz@2Sa.15.27-1Ch': {
        '2samuel:17:20',    # 본문 표기 '아히마하스' — 17:17과 같은 사람 (KJV Ahimaaz, 和合本 亞希瑪斯)
    },
    'Media@2Ki.17.6-Act': {
        'isaiah:21:2',      # 본문 표기 '매대' (KJV Media)
    },
}

# 본문을 보면 다른 사람·다른 곳이거나, 본문만으로는 알 수 없는 절
DROP = {
    # 베스도 총독 때(행 24:27 뒤)의 '가이사' — 글라우디오(행 11:28, 18:2) 다음 황제 때 일
    'Claudius@Act.11.28-': {'acts:25:8', 'acts:25:10'},
    # 엘르아살을 장사한 '에브라임 산지 … 비느하스가 받은 산' — 사울의 기브아(베냐민)가 아님
    'Gibeah@Jos.18.28-Hos': {'joshua:24:33'},
    # 본문은 '그레데' — 갑돌이라는 이름이 나오는 절이 아님
    'Caphtor@Deu.2.23-Tit': {'acts:27:7', 'acts:27:12'},
    # 유다의 이스르엘(수 15:56) 기사인데, 이 세 절은 길보아 싸움(삼상 31장) 때의 북쪽 이스르엘
    'Jezreel@Jos.15.56-2Sa': {'1samuel:29:1', '1samuel:29:11', '2samuel:4:4'},
    # '남방 라마 곧 바알랏 브엘' — 시므온 지파의 다른 라마
    'Ramah@Jos.18.25-Mat': {'joshua:19:8'},
    # '스불론 땅 아얄론' — 단 지파의 아얄론이 아님
    'Aijalon@Jos.10.12-2Ch': {'judges:12:12'},
    # '막달라 마리아'라는 사람 이름 — 마가단과 막달라가 같은 곳인지는 본문으로 알 수 없음 (사람 감수)
    'Magadan@Mat.15.39-Jhn': {'matthew:27:56', 'matthew:27:61', 'matthew:28:1'},
    # 본문은 '바로'뿐 — 어느 바로인지 본문으로는 알 수 없음. 이름이 나오는 절은 렘 44:30 하나 (ADD)
    'Hophra@Jer.37.5-Ezk': {'jeremiah:37:5', 'jeremiah:37:7', 'jeremiah:37:11',
                            'jeremiah:43:9', 'jeremiah:47:1'},
    # 기사는 아사 때의 벤하닷(다브림몬의 아들). 아합 때(왕상 20장)의 벤하닷이 같은 사람인지는
    # 본문으로 알 수 없음 (사람 감수)
    'Ben-hadad@1Ki.15.18-Jer': {'1kings:20:1', '1kings:20:2', '1kings:20:5'},
    # 기사는 '시브온의 아들 아나'(창 36:24). 36:20의 아나는 세일의 자손으로 시브온과 나란히 나옴 (사람 감수)
    'Anah@Gen.36.2-1Ch': {'genesis:36:20'},
}

# 그 이름이 본문에 글자 그대로 있는 절
ADD = {
    'Hophra@Jer.37.5-Ezk': ['jeremiah:44:30'],  # '애굽 왕 바로 호브라'
}

_cache = {}


def korv(ref):
    """개역한글 본문 한 절 (없으면 빈 글)."""
    book, ch, v = ref.split(':')
    key = (book, ch)
    if key not in _cache:
        with open('assets/bible/korv/%s/%s.json' % (book, ch), encoding='utf-8') as f:
            _cache[key] = json.load(f)
    verses = _cache[key]
    i = int(v)
    t = verses[i - 1] if 1 <= i <= len(verses) else ''
    return t if isinstance(t, str) else ''


def is_hangul(s):
    return any('\uac00' <= c <= '\ud7a3' for c in s)


def forms(e):
    return [e['title']] + [a for a in e['aliases'] if is_hangul(a)]


def order(ref):
    book, ch, v = ref.split(':')
    return (BOOKS.index(book), int(ch), int(v))


def fix(entries):
    """entries 를 그 자리에서 고치고, 바뀐 내용을 글줄 목록으로 돌려준다."""
    log = []
    keys = {e['key'] for e in entries}
    for table in (KEEP, DROP, ADD):
        for k in table:
            if k not in keys:
                raise SystemExit('목록에 없는 key: %s' % k)
    for e in entries:
        k = e['key']
        names = forms(e)
        keep, drop = KEEP.get(k, ()), DROP.get(k, ())
        refs = []
        for r in list(e['refs']) + ADD.get(k, []):
            if r in refs:
                continue
            if r in drop:
                log.append('%s %s  - %s (다른 사람·곳이거나 알 수 없음)' % (e['title'], k, r))
                continue
            named = any(n in korv(r) for n in names)
            if not named and r not in keep:
                log.append('%s %s  - %s (본문에 이름 없음)' % (e['title'], k, r))
                continue
            if r not in e['refs']:
                if not named:
                    raise SystemExit('ADD 절에 이름이 없음: %s %s' % (k, r))
                log.append('%s %s  + %s' % (e['title'], k, r))
            refs.append(r)
        refs.sort(key=order)
        if refs != e['refs'] and sorted(refs) == sorted(e['refs']):
            log.append('%s %s  순서 바로잡음' % (e['title'], k))
        e['refs'] = refs
        if not refs:
            raise SystemExit('구절이 하나도 안 남음: %s' % k)
        if k in DROP and e['refCount'] != -1:
            log.append('%s %s  refCount %d → -1 (모름)' % (e['title'], k, e['refCount']))
            e['refCount'] = -1
    return log


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    with open(PATH, encoding='utf-8') as f:
        doc = json.load(f)
    log = fix(doc['entries'])
    for line in log:
        print(line)
    print('바뀐 것 %d건' % len(log))
    if '--check' in sys.argv:
        sys.exit(1 if log else 0)
    if log:
        # build_names.dart 의 jsonEncode 와 같은 모양 (한 줄, 한글 그대로)
        with open(PATH, 'w', encoding='utf-8', newline='') as f:
            f.write(json.dumps(doc, ensure_ascii=False, separators=(',', ':')))
        print('WROTE', PATH)


if __name__ == '__main__':
    main()
