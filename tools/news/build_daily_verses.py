# 오늘의 말씀 목록 → assets/data/daily_verses.json  (365절 = 하루에 하나씩 한 해)
# 널리 사랑받는 절만 고른다. 풀이는 붙이지 않고 개역한글 본문 그대로 보여 준다.
# 카드에 그 절만 홀로 나오므로: 앞뒤를 읽어야 바르게 알 수 있는 절, 심판 선언, 문장 중간에서 끊기는 절,
# 이단이 뜻을 바꿔 자주 끌어 쓰는 절(CONTENT_POLICY.md)은 넣지 않는다.
#
# 실행:  python tools/news/build_daily_verses.py
# 아래 가운데 하나라도 걸리면 파일을 쓰지 않고 멈춘다:
#   없는 장·절 / 빈 절(앞뒤 절에 합쳐진 절) / 세 절 넘게 / 너무 긴 글 / 같은 절 두 번 / 범위가 겹침 /
#   새로 넣은 절이 문장 중간에서 끝남 / 모두 365절이 아님 / 67과 서로소가 아님(DailyVerse.indexFor가 67씩 건너뜀) /
#   번역본마다 절 번호가 어긋날 수 있는 자리 (아래 '절 번호 맞춤')
#
# 절 번호 맞춤: 앱은 읽는 번역본(korv·kjv·chiun)에서 같은 번호의 절을 그대로 꺼낸다(DailyVerse.forDay).
# 그래서 모든 절에 대해 ① 세 번역본에서 그 장의 절 수가 같고 ② 그 장에 빈 절(합쳐진 절)이 어느 번역본에도
# 없어야 한다. (고후 13:13 — 개역한글의 축도가 KJV·和合本에서는 13:14이고 13:13은 문안 인사라서 뺌.)
# ①②에 걸려도 그 절이 같은 말씀임을 세 본문을 나란히 읽어 확인한 것만 SAME_VERSE에 까닭과 함께 적는다.
# 다만 고른 절이나 바로 앞뒤 절이 빈 절이면 SAME_VERSE에 적어도 받지 않는다.
#
# 내용 기준 (2026-12-26 검토): 낱말 하나만 보고 빼지 않고 내용을 본다(슥 9:9는 종려주일 말씀이라 둠).
# 이야기 한 토막·말하는 이가 드러나지 않는 절·앞 절을 받는 말로 시작하는 절·저주나 화로 끝나는 절·
# 같은 말씀이 이미 있는 평행 구절은 넣지 않는다.
#
# 차례를 바꾸지 말 것: 앱은 (날 수 × 67) % 전체 수 번째 절을 고른다. REFS(처음 174절)는 그대로 두고
# 새 절은 REFS_MORE 끝에만 더한다. (전체 수가 바뀌면 지난날에 나왔던 절도 달라진다 — 저장된 '나의 오늘'은
# 본문을 함께 저장하므로 바뀌지 않는다.)
import json, math, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOTAL = 365          # 하루에 하나
STEP = 67            # lib/services/news_service.dart DailyVerse.indexFor 와 같은 수
MAX_VERSES = 3
MAX_LEN_OLD = 230    # 처음 174절에 쓰던 기준 (이사야 43:1-2가 201자)
MAX_LEN = 200        # 새로 넣는 절
# 새 절이 이 글자로 끝나면 문장이 끝나지 않은 것으로 본다 ('~하며', '~하고', '~하시니', '~하사' …)
OPEN_ENDINGS = '며고되니나요매새와사즉늘'
VERSIONS = ('korv', 'kjv', 'chiun')
# 장의 절 수가 다르거나 그 장에 빈 절이 있지만, 세 본문을 나란히 읽어 같은 말씀임을 확인한 절 (2026-12-26)
SAME_VERSE = {
    '3john 1:11': 'KJV는 14절과 15절을 한 절로 묶어 14절까지 — 11절은 세 번역본이 같은 말씀',
    'deuteronomy 6:5': '개역한글 19절이 빈 절 — 5절은 같은 말씀',
    'mark 11:24': '개역한글 26절이 빈 절 — 24절은 같은 말씀',
    'luke 1:37': '和合本 2절이 빈 절 — 37절은 같은 말씀',
    'luke 2:14': '和合本 35절이 빈 절 — 14절은 같은 말씀',
    'luke 2:10-11': '和合本 35절이 빈 절 — 10–11절은 같은 말씀',
    'acts 1:8': '和合本 25절이 빈 절 — 8절은 같은 말씀',
    'acts 4:12': '和合本 30절이 빈 절 — 12절은 같은 말씀',
    'ephesians 6:10': '和合本 3절이 빈 절 — 10절은 같은 말씀',
    'deuteronomy 4:31': '和合本 33절이 빈 절 — 31절은 같은 말씀',
    'deuteronomy 30:19-20': '개역한글·和合本 10절이 빈 절 — 19–20절은 같은 말씀',
    'joshua 21:45': '和合本 10절이 빈 절 — 45절은 같은 말씀',
    '1chronicles 16:11': '개역한글·和合本 13절, 和合本 40절이 빈 절 — 11절은 같은 말씀',
    'ezekiel 18:23': '和合本 11절이 빈 절 — 23절은 같은 말씀',
    'matthew 18:20': '개역한글 11절이 빈 절 — 20절은 같은 말씀',
    'colossians 2:6-7': '和合本 21절이 빈 절 — 6–7절은 같은 말씀',
}

# 처음 174절 (2026-12-18). 그대로 둔다.
REFS = """
genesis 1:1|genesis 28:15|exodus 14:14|exodus 20:12|numbers 6:24-26|deuteronomy 6:5|deuteronomy 31:6|deuteronomy 31:8
joshua 1:8|joshua 1:9|joshua 24:15|1samuel 16:7|2chronicles 7:14|nehemiah 8:10|job 23:10
psalms 1:1-2|psalms 16:8|psalms 18:1-2|psalms 19:1|psalms 19:14|psalms 23:1|psalms 23:4|psalms 23:6|psalms 27:1|psalms 27:14
psalms 30:5|psalms 34:8|psalms 34:18|psalms 37:4|psalms 37:5|psalms 40:1|psalms 42:1|psalms 46:1|psalms 46:10|psalms 51:10
psalms 55:22|psalms 56:3|psalms 62:1|psalms 84:10|psalms 90:12|psalms 91:1-2|psalms 100:4|psalms 103:1-2|psalms 107:1
psalms 118:24|psalms 119:11|psalms 119:105|psalms 121:1-2|psalms 126:5|psalms 127:1|psalms 133:1|psalms 139:23-24|psalms 145:18
proverbs 3:5-6|proverbs 4:23|proverbs 15:1|proverbs 16:3|proverbs 16:9|proverbs 17:17|proverbs 18:10|proverbs 22:6|proverbs 27:17
ecclesiastes 3:1|ecclesiastes 3:11|ecclesiastes 12:1
isaiah 9:6|isaiah 26:3|isaiah 40:8|isaiah 40:31|isaiah 41:10|isaiah 43:1-2|isaiah 43:19|isaiah 53:5|isaiah 55:8-9|isaiah 60:1
jeremiah 29:11|jeremiah 33:3|lamentations 3:22-23|micah 6:8|habakkuk 3:17-18|zephaniah 3:17|malachi 4:2
matthew 5:3|matthew 5:9|matthew 5:14|matthew 5:16|matthew 6:33|matthew 6:34|matthew 7:7|matthew 11:28|matthew 11:29|matthew 22:37-39|matthew 28:19-20
mark 10:45|mark 11:24|luke 1:37|luke 2:14|luke 6:31|luke 19:10
john 1:1|john 1:12|john 1:14|john 3:16|john 8:12|john 8:32|john 10:10|john 11:25-26|john 13:34|john 14:1|john 14:6|john 14:27|john 15:5|john 15:12|john 16:33
acts 1:8|acts 4:12|acts 16:31
romans 1:16|romans 5:8|romans 8:1|romans 8:28|romans 8:38-39|romans 10:9-10|romans 12:1|romans 12:2|romans 12:12|romans 15:13
1corinthians 10:13|1corinthians 13:4-5|1corinthians 13:13|1corinthians 15:58|1corinthians 16:13-14
2corinthians 4:16|2corinthians 5:7|2corinthians 5:17|2corinthians 12:9
galatians 2:20|galatians 5:22-23|galatians 6:9|ephesians 2:8-9|ephesians 3:20|ephesians 4:32|ephesians 6:10
philippians 1:6|philippians 2:3|philippians 4:4|philippians 4:6-7|philippians 4:13|philippians 4:19
colossians 3:15|colossians 3:17|colossians 3:23|1thessalonians 5:16-18|2timothy 1:7|2timothy 3:16-17
hebrews 4:12|hebrews 4:16|hebrews 11:1|hebrews 11:6|hebrews 12:1-2|hebrews 13:8
james 1:5|james 1:12|james 1:17|james 4:8|1peter 5:7|2peter 3:9|1john 1:9|1john 4:8|1john 4:18|1john 4:19
revelation 3:20|revelation 21:4|revelation 22:20
"""

# 2026-12-26 더한 191절. 성경 전체에 고르게 (오경·역사서·선지서·복음서·짧은 서신을 더 넣음).
# 같은 날 검토에서 15절을 빼고 다른 15절로 바꿈, 전 4:9-10은 4:9만 (맨 아래 REMOVED 참고).
REFS_MORE = """
genesis 1:31|genesis 8:22
exodus 15:2|exodus 15:13|exodus 33:14|exodus 34:6
leviticus 19:2|leviticus 19:18|leviticus 26:12
deuteronomy 4:31|deuteronomy 8:3|deuteronomy 10:12-13|deuteronomy 30:19-20|deuteronomy 32:4
joshua 1:5-6|joshua 21:45
judges 6:12
ruth 2:12
1samuel 2:2|1samuel 3:10|1samuel 7:12|1samuel 12:24
2samuel 7:22|2samuel 22:29|2samuel 22:31
1kings 8:56
1chronicles 16:11|1chronicles 28:20|1chronicles 29:11
2chronicles 15:7|2chronicles 20:15
ezra 7:10
nehemiah 9:6|nehemiah 9:31
job 19:25|job 28:28|job 42:5
psalms 4:8|psalms 86:5|psalms 32:8|psalms 34:4|psalms 50:15|psalms 73:26|psalms 103:8|psalms 139:13-14|psalms 147:3
proverbs 1:7|proverbs 10:12|proverbs 16:24|proverbs 16:32|proverbs 19:21|proverbs 28:13|proverbs 30:5
ecclesiastes 4:9|ecclesiastes 12:13
songofsolomon 8:7
isaiah 1:18|isaiah 12:2|isaiah 26:4|isaiah 40:11|isaiah 41:13|isaiah 43:25|isaiah 44:22|isaiah 49:15|isaiah 53:6|isaiah 54:10|isaiah 55:6-7
jeremiah 9:23-24|jeremiah 10:6|jeremiah 17:7-8|jeremiah 17:14|jeremiah 29:12-13|jeremiah 31:3
lamentations 3:25-26
ezekiel 18:23|ezekiel 34:11-12|ezekiel 36:26-27
daniel 2:20
hosea 6:1|hosea 6:6|hosea 10:12
joel 2:21
amos 5:24
jonah 2:9
micah 5:2|micah 7:7|micah 7:18-19
nahum 1:7
habakkuk 2:14|habakkuk 2:20
zechariah 4:6|zechariah 9:9
malachi 3:6
matthew 1:23|matthew 5:10|matthew 5:44|matthew 6:6|matthew 6:9-10|matthew 6:21|matthew 6:26|matthew 16:24|matthew 18:20|matthew 24:35
mark 1:15|mark 2:17|mark 16:15
luke 2:10-11|luke 11:28|luke 6:36|luke 11:13|luke 12:6-7|luke 15:7|luke 16:10|luke 18:16-17
john 1:4-5|john 3:17|john 4:14|john 6:35|john 10:27-28|john 14:2-3|john 17:3
acts 2:42|acts 20:24|acts 20:35
romans 3:23-24|romans 6:23|romans 8:18|romans 8:26|romans 12:21|romans 14:8
1corinthians 1:18|1corinthians 6:19-20|1corinthians 10:31|1corinthians 15:10
2corinthians 1:3-4|2corinthians 3:17|2corinthians 4:17-18|2corinthians 5:21|2corinthians 9:15
galatians 3:28|galatians 5:1|galatians 6:2
ephesians 2:10|ephesians 4:2-3|ephesians 4:29|ephesians 5:8
philippians 1:21|philippians 3:13-14|philippians 4:8
colossians 1:13-14|colossians 2:6-7|colossians 3:1-2
1thessalonians 5:11|1thessalonians 5:23-24
2thessalonians 3:3|2thessalonians 3:16
1timothy 1:15|1timothy 2:5|1timothy 6:6-8
2timothy 2:15|2timothy 4:7-8
titus 2:14|titus 3:5-7
philemon 1:7
hebrews 4:15|hebrews 7:25|hebrews 10:24-25|hebrews 13:5
james 1:2-4|james 1:19-20|james 1:22|james 5:16
1peter 1:8-9|1peter 1:18-19|1peter 4:8|1peter 5:10
2peter 1:5-7|2peter 3:18
1john 1:5|1john 2:17|1john 3:1|1john 3:18|1john 4:9-10|1john 4:16
2john 1:3
3john 1:11
jude 1:20-21|jude 1:24-25
revelation 1:8|revelation 4:11|revelation 22:21
"""


def parse(block):
    for ref in block.replace('\n', '|').split('|'):
        ref = ref.strip()
        if ref:
            yield ref


def open_ending(text):
    """문장이 끝나지 않고 다음 절로 이어지는 끝인지."""
    if text[-1] in OPEN_ENDINGS:
        return True
    # '~하신지라'·'~하는지라'(ㄴ 받침 + 지라)는 이어 주는 끝. '~할지라'(ㄹ 받침)는 문장 끝이라 둔다.
    if text.endswith('지라') and len(text) > 2 and '가' <= text[-3] <= '힣':
        return (ord(text[-3]) - 0xAC00) % 28 == 4
    return False


def blank(v):
    return len(str(v).strip()) < 2      # '' 또는 和合本의 'a' = 합쳐진 절


def aligned(ref, book, ch, v1, v2):
    """세 번역본에서 같은 번호가 같은 말씀인지. 아니면 ValueError."""
    chapters = {}
    for ver in VERSIONS:
        f = ROOT / 'assets/bible' / ver / book / f'{ch}.json'
        if not f.exists():
            raise ValueError(f'{ver}에 이 장이 없음')
        chapters[ver] = json.loads(f.read_text(encoding='utf-8'))
    counts = {ver: len(c) for ver, c in chapters.items()}
    if len(set(counts.values())) > 1 and ref not in SAME_VERSE:
        raise ValueError(f'번역본마다 이 장의 절 수가 다름 {counts} — 확인했으면 SAME_VERSE에 까닭을 적을 것')
    blanks = {ver: [i + 1 for i, t in enumerate(c) if blank(t)] for ver, c in chapters.items()}
    if any(blanks.values()) and ref not in SAME_VERSE:
        raise ValueError(f'이 장에 빈 절이 있음 { {k: v for k, v in blanks.items() if v} } — '
                         '절 번호가 어긋날 수 있음. 세 본문을 읽어 확인했으면 SAME_VERSE에 까닭을 적을 것')
    for ver, c in chapters.items():
        for v in range(v1 - 1, v2 + 2):          # 고른 절과 바로 앞뒤 절 (SAME_VERSE에 있어도 안 받음)
            if not 1 <= v <= len(c):
                if v1 <= v <= v2:
                    raise ValueError(f'{ver}에 {v}절이 없음')
                continue
            if blank(c[v - 1]):
                where = '고른 절' if v1 <= v <= v2 else '바로 옆 절'
                raise ValueError(f'{ver} {v}절이 빈 절({where}) — 절 번호가 어긋날 수 있음')


def load(ref, max_len, strict_ending):
    """(항목, 본문) 또는 ValueError."""
    try:
        book, cv = ref.split(' ')
        ch, vs = cv.split(':')
        v1, v2 = vs.split('-') if '-' in vs else (vs, vs)
        ch, v1, v2 = int(ch), int(v1), int(v2)
    except Exception:
        raise ValueError('적는 꼴이 틀림 (book ch:v 또는 book ch:v1-v2)')
    f = ROOT / 'assets/bible/korv' / book / f'{ch}.json'
    if not f.exists():
        raise ValueError('없는 책·장')
    verses = json.loads(f.read_text(encoding='utf-8'))
    if not (1 <= v1 <= v2 <= len(verses)):
        raise ValueError(f'없는 절 (이 장은 {len(verses)}절까지)')
    if v2 - v1 + 1 > MAX_VERSES:
        raise ValueError(f'{MAX_VERSES}절을 넘음')
    parts = [str(verses[i - 1]).strip() for i in range(v1, v2 + 1)]
    if not all(parts):
        raise ValueError('빈 절(앞뒤 절에 합쳐진 절)이 들어 있음')
    text = ' '.join(parts)
    if len(text) > max_len:
        raise ValueError(f'너무 김 ({len(text)}자 > {max_len}자)')
    if strict_ending and open_ending(text):
        raise ValueError(f'문장 중간에서 끝남 (…{text[-12:]})')
    aligned(ref, book, ch, v1, v2)
    return {'book': book, 'ch': ch, 'v1': v1, 'v2': v2}, text


# 검토에서 뺀 절 — 다시 넣지 않도록 적어 둔다 (목록에 다시 나오면 멈춤)
REMOVED = {
    'psalms 16:11': "저장된 개역한글 본문에 KJV·和合本의 가운데 구절('주의 앞에는 기쁨이…')이 없음 — 종이 성경 대조 전까지 뺌",
    'luke 4:18-19': "'내게 기름을 부으시고'의 '나'가 누구인지 없이 나옴 — 홀로 떼어 잘못 쓰이기 쉬움",
    '2corinthians 13:13': '개역한글에서만 축도 — KJV·和合本 13:13은 문안 인사(축도는 13:14)',
    '2kings 6:17': '이야기 한 토막 (누가 기도하는지, 저·사환이 누구인지 없음)',
    'daniel 12:3': '마지막 때 본문의 한 절 — 홀로 떼어 잘못 쓰이기 쉬움',
    'numbers 23:19': "'인자가 아니시니'가 예수님의 칭호 인자와 헷갈림 — 홀로 떼어 잘못 쓰이기 쉬움",
    'isaiah 46:4': "'그리하겠고'가 앞 절을 받음",
    'acts 10:43': "'저'가 누구인지 없음",
    'matthew 1:21': '주어가 없음 (앞 절을 이어 받음)',
    'daniel 3:17-18': "'만일 그럴 것이면'으로 시작 — 앞을 알아야 함",
    'genesis 50:20-21': '요셉이 형들에게 하는 말 — 앞을 알아야 함',
    'deuteronomy 33:27': "'멸하라 하시도다'로 끝남",
    'genesis 12:2-3': "'하신지라'로 끝나고, 아브람에게 주신 약속(저주하리니)이 읽는 이에게 하신 말처럼 읽힘",
    'matthew 7:12': '누가복음 6:31과 같은 말씀 (이미 있음)',
    'isaiah 7:14': '마태복음 1:23과 같은 말씀 (마태 쪽이 홀로 읽기 쉬움)',
    'luke 1:46-48': "'나'가 마리아 — 말하는 이를 알아야 함",
    'haggai 2:4': '절반이 사람 이름 부름 — 홀로 읽기 어려움',
    'ecclesiastes 4:9-10': "10절이 '화가 있으리라'로 끝남 — 4:9만 씀",
}

out, bad = [], []
used = set()
for block, max_len, strict in ((REFS, MAX_LEN_OLD, False), (REFS_MORE, MAX_LEN, True)):
    for ref in parse(block):
        if ref in REMOVED:
            bad.append(f'{ref}: 검토에서 뺀 절 ({REMOVED[ref]})')
            continue
        try:
            item, _ = load(ref, max_len, strict)
        except ValueError as e:
            bad.append(f'{ref}: {e}')
            continue
        for o in out:  # 같은 절 두 번 · 겹치는 범위
            if o['book'] == item['book'] and o['ch'] == item['ch'] \
                    and o['v1'] <= item['v2'] and item['v1'] <= o['v2']:
                same = (o['v1'], o['v2']) == (item['v1'], item['v2'])
                bad.append(f"{ref}: {'같은 절이 두 번' if same else '범위가 겹침'} "
                           f"({o['book']} {o['ch']}:{o['v1']}-{o['v2']})")
                break
        else:
            out.append(item)
            used.add(ref)

for ref in SAME_VERSE:
    if ref not in used:
        bad.append(f'{ref}: SAME_VERSE에 있지만 목록에 없음 (지울 것)')
if not bad and len(out) != TOTAL:
    bad.append(f'모두 {TOTAL}절이어야 하는데 {len(out)}절')
if not bad and math.gcd(STEP, len(out)) != 1:
    bad.append(f'{len(out)}은 {STEP}과 서로소가 아님 — 모든 절이 한 번씩 나오지 않는다')
if bad:
    print('문제 %d건:' % len(bad))
    for b in bad:
        print(' -', b)
    sys.exit(1)

(ROOT / 'assets/data/daily_verses.json').write_text(
    json.dumps(out, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
print(len(out), '절')
