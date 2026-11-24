"""
HistoricalChristianFaith/Commentaries-Database 의 sqlite 덤프에서
공개 도메인 영역본만 골라 교부 주석을 장별 JSON으로 추출.

원본: https://github.com/HistoricalChristianFaith/Commentaries-Database/releases (commentaries.sqlite)
사용: python tools/build_commentary.py <commentaries.sqlite 경로>

출력: assets/data/commentary/{bookKey}/{chapter}.json
포맷:
  {
    "chapter": 1,
    "book": "genesis",
    "source": "...",
    "verses": {"1": "...", "1-5": "..."},              # 영문 원문
    "attributions": {"1": "Augustine of Hippo|Exposition on Psalm 1", ...}
    "korean_verses": {...}                              # 한글 번역 (있는 항목만, 별도 단계에서 추가)
  }

저작권 원칙 (2026-11-24 재구성):
  - 19세기 공개 도메인 영역본이 확인되는 작품만 사용
    (Ante-Nicene Fathers, Nicene and Post-Nicene Fathers, Library of the Fathers, Catena Aurea - Newman 역)
  - 제목이 전부 대문자인 항목은 Ancient Christian Commentary on Scripture(현대, 저작권) 인용 형식이라 제외
  - 제목이 없는 항목은 출처를 확인할 수 없어 제외
  - 아퀴나스·히에로니무스·비드·테오필락트의 주석 단행본 등은 영역본이 현대 출판물이라 제외
용량 제어:
  - txt 길이 [120, 700] 범위로 절삭/필터
  - 구절마다 1명 주석만 (선호도 순)
"""
import sqlite3, json, io, sys, pathlib, re
from collections import defaultdict, Counter

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'data' / 'commentary'
# 66권 정경의 장 수 (번들 번역본 기준) — 제2경전·없는 장은 제외
CANON = {b.name: len(list(b.iterdir())) for b in (ROOT / 'assets' / 'bible' / 'korv').iterdir()}
# 장별 절 수 — 없는 절(예: 마 6:38)을 가리키는 주석은 제외
VERSES = {
    (b.name, int(f.stem)): len(json.load(open(f, encoding='utf-8')))
    for b in (ROOT / 'assets' / 'bible' / 'korv').iterdir() for f in b.iterdir()
}
SOURCE = 'Church Fathers — public-domain 19th-century translations (ANF, NPNF, Library of the Fathers, Catena Aurea)'

# 우선순위(앞일수록 먼저 채택)
PREFERRED_FATHERS = [
    'John Chrysostom', 'Augustine of Hippo', 'Thomas Aquinas',
    'Jerome', 'Bede', 'Origen of Alexandria', 'Ambrose of Milan',
    'Cyril of Alexandria', 'Gregory the Dialogist',
    'Theophylact of Ohrid', 'Theodoret of Cyrus',
    'Tertullian', 'Irenaeus',
]
FATHER_RANK = {f: i for i, f in enumerate(PREFERRED_FATHERS)}

# 공개 도메인 영역본이 확인되는 작품 (source_title 접두어). '*'는 전 작품.
# 'Catena Aurea'는 아퀴나스가 엮은 교부 주석 모음 (Newman 역, 1841–45).
PD_WORKS = {
    'John Chrysostom': ['Catena Aurea', 'Homily on the Gospel of Matthew', 'Homily on the Gospel of John',
                        'Homily on Acts', 'Homily on Romans', 'Homily on 1 Corinthians', 'Homily on 2 Corinthians',
                        'Homily on Galatians', 'Homily on Ephesians', 'Homily on Philippians', 'Homily on Colossians',
                        'Homily on 1 Thessalonians', 'Homily on 2 Thessalonians', 'Homily on 1 Timothy',
                        'Homily on 2 Timothy', 'Homily on Titus', 'Homily on Philemon', 'Homily on Hebrews',
                        'Commentary on Galatians', 'Homilies on the Statues'],
    'Augustine of Hippo': ['Catena Aurea', 'Exposition on Psalm', 'Tractates on John', 'The Harmony of the Gospels',
                           'City of God', 'Confessions', 'On the Trinity', "Our Lord's Sermon on the Mount",
                           'Homilies on the First Epistle of John', 'On Christian Doctrine', 'Enchiridion'],
    'Cyril of Alexandria': ['Catena Aurea', 'Commentary on the Gospel of John', 'Commentary on the Gospel of Luke'],
    'Gregory the Dialogist': ['Catena Aurea', 'Morals on the Book of Job', 'Pastoral Rule'],
    'Tertullian': ['*'],
    'Irenaeus': ['*'],
    'Origen of Alexandria': ['Catena Aurea', 'Contra Celsum', 'De Principiis', 'Commentary on the Gospel of John',
                             'Commentary on the Gospel of Matthew'],
    'Jerome': ['Catena Aurea', 'Letter', 'Against Jovinianus', 'Against Helvidius', 'Against Vigilantius'],
    'Ambrose of Milan': ['Catena Aurea', 'On the Holy Spirit', 'On the Mysteries', 'On the Duties of the Clergy',
                         'Exposition of the Christian Faith', 'Of the Christian Faith'],
    'Theodoret of Cyrus': ['Ecclesiastical History', 'Dialogue'],
    'Bede': ['Catena Aurea', 'Ecclesiastical History'],
    'Theophylact of Ohrid': ['Catena Aurea'],
    'Thomas Aquinas': [],
}

MAX_LEN = 700
MIN_LEN = 120


def is_public_domain(father, title):
    if not title or title == title.upper():
        return False
    if re.search(r'\[[^\]]+\]', title):
        return False
    works = PD_WORKS.get(father, [])
    return '*' in works or any(title.startswith(w) for w in works)


def decode_location(loc):
    """location = chapter * 1000000 + verse. 반환: (chapter, verse)"""
    if loc is None: return (None, None)
    return (loc // 1000000, loc % 1000000)


def clean(txt):
    """불필요한 공백·인용·마크업 제거, 길이 제한."""
    if not txt: return ''
    t = txt.strip()
    t = re.sub(r'^\[[^\]]+\]\s*', '', t)
    t = re.sub(r'\s+', ' ', t)
    if len(t) > MAX_LEN:
        # 문장 경계에서 자르기
        cut = t.rfind('.', 0, MAX_LEN)
        if cut < MIN_LEN: cut = MAX_LEN
        t = t[:cut + 1] + ' ...'
    return t


def key_for_locs(loc_start, loc_end):
    """verse key — 단일은 '1', 범위는 '1-5'."""
    c1, v1 = decode_location(loc_start)
    c2, v2 = decode_location(loc_end)
    if c1 != c2 or v1 is None:
        return None, None  # 장 건너뛰는 주석은 무시
    if v1 == v2:
        return c1, str(v1)
    return c1, f'{v1}-{v2}'


def main(db):
    c = sqlite3.connect(db).cursor()
    c.execute('''
      SELECT father_name, book, location_start, location_end, txt, source_title
      FROM commentary
      WHERE txt IS NOT NULL AND book IS NOT NULL
    ''')

    # (book, chapter, verseKey) → (rank, father, cleaned_text, title)
    picked = {}
    for father, book, ls, le, txt, title in c.fetchall():
        if father not in FATHER_RANK or not is_public_domain(father, title):
            continue
        chapter, verse_key = key_for_locs(ls, le)
        if chapter is None or chapter > CANON.get(book, 0): continue
        if decode_location(ls)[1] > VERSES.get((book, chapter), 0): continue
        cleaned = clean(txt)
        if len(cleaned) < MIN_LEN: continue
        key = (book, chapter, verse_key)
        rank = FATHER_RANK[father]
        if key not in picked or rank < picked[key][0]:
            picked[key] = (rank, father, cleaned, title.strip())

    by_chapter = defaultdict(lambda: defaultdict(dict))
    duplicates = 0
    for (book, ch, vkey), (_, father, txt, title) in sorted(
            picked.items(), key=lambda kv: (kv[0][0], kv[0][1], int(kv[0][2].split('-')[0]))):
        # 같은 장에서 원문이 똑같은 주석이 여러 절에 붙은 경우 첫 절만 남긴다
        if any(t == txt for t, _ in by_chapter[book][ch].values()):
            duplicates += 1
            continue
        by_chapter[book][ch][vkey] = (txt, f'{father}|{title}')
    print(f'removed duplicate excerpts: {duplicates}')

    # 기존 파일 정리
    OUT.mkdir(parents=True, exist_ok=True)
    for p in OUT.rglob('*.json'):
        p.unlink()
    for d in sorted(OUT.rglob('*'), key=lambda p: -len(str(p))):
        if d.is_dir() and not list(d.iterdir()):
            d.rmdir()

    chapter_count = 0
    for book, chapters in by_chapter.items():
        book_dir = OUT / book
        book_dir.mkdir(parents=True, exist_ok=True)
        for ch, verses in chapters.items():
            payload = {
                'book': book,
                'chapter': ch,
                'source': SOURCE,
                'verses': {k: v[0] for k, v in verses.items()},
                'attributions': {k: v[1] for k, v in verses.items()},
            }
            with open(book_dir / f'{ch}.json', 'w', encoding='utf-8', newline='\n') as f:
                json.dump(payload, f, ensure_ascii=False, separators=(',', ':'))
            chapter_count += 1

    total_size = sum(p.stat().st_size for p in OUT.rglob('*.json'))
    print(f'entries: {len(picked)}, chapters: {chapter_count}, books: {len(by_chapter)}')
    print(f'total size: {total_size / 1024 / 1024:.2f} MB')
    print('by father:', Counter(v[1] for v in picked.values()).most_common())


main(sys.argv[1])
