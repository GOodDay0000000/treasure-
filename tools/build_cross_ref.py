"""
OpenBible.info 교차참조(CC BY 4.0)를 앱 bookKey 포맷으로 변환.
원본: https://www.openbible.info/labs/cross-references/ (cross-references.zip)
사용: python tools/build_cross_ref.py <cross-references.zip 경로>
출력: assets/data/cross_references.json
포맷: {"genesis:1:1": ["psalms:33:6", "john:1:1", ...], ...}

- 투표(votes) 0 이하인 참조는 제외, 구절당 투표 많은 순으로 최대 MAX_PER_VERSE개
- 범위 참조(Rom.1.19-Rom.1.20)는 시작 절로 연결
- 번들 번역본(korv)에 없는 장·절을 가리키는 참조는 제외
"""
import json, io, sys, os, pathlib, zipfile, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'data' / 'cross_references.json'
BIBLE = ROOT / 'assets' / 'bible' / 'korv'
MAX_PER_VERSE = 40

# OpenBible(OSIS) 책 이름 → 앱 bookKey
OSIS = dict(zip(
    'Gen Exod Lev Num Deut Josh Judg Ruth 1Sam 2Sam 1Kgs 2Kgs 1Chr 2Chr Ezra Neh Esth Job Ps Prov '
    'Eccl Song Isa Jer Lam Ezek Dan Hos Joel Amos Obad Jonah Mic Nah Hab Zeph Hag Zech Mal '
    'Matt Mark Luke John Acts Rom 1Cor 2Cor Gal Eph Phil Col 1Thess 2Thess 1Tim 2Tim Titus Phlm '
    'Heb Jas 1Pet 2Pet 1John 2John 3John Jude Rev'.split(),
    'genesis exodus leviticus numbers deuteronomy joshua judges ruth 1samuel 2samuel 1kings 2kings '
    '1chronicles 2chronicles ezra nehemiah esther job psalms proverbs ecclesiastes songofsolomon isaiah '
    'jeremiah lamentations ezekiel daniel hosea joel amos obadiah jonah micah nahum habakkuk zephaniah '
    'haggai zechariah malachi matthew mark luke john acts romans 1corinthians 2corinthians galatians '
    'ephesians philippians colossians 1thessalonians 2thessalonians 1timothy 2timothy titus philemon '
    'hebrews james 1peter 2peter 1john 2john 3john jude revelation'.split()))
assert len(OSIS) == 66

# 장별 절 수 (참조 유효성 검사용)
verse_counts = {}
for book in OSIS.values():
    for f in os.listdir(BIBLE / book):
        verse_counts[(book, int(f[:-5]))] = len(json.load(open(BIBLE / book / f, encoding='utf-8')))


def convert(ref):
    """'Gen.1.1' 또는 'Rom.1.19-Rom.1.20' → 'genesis:1:1' (범위는 시작 절)."""
    start = ref.split('-')[0]
    parts = start.split('.')
    if len(parts) != 3 or parts[0] not in OSIS:
        return None
    book, ch, v = OSIS[parts[0]], int(parts[1]), int(parts[2])
    if verse_counts.get((book, ch), 0) < v:
        return None
    return f'{book}:{ch}:{v}'


src = sys.argv[1]
lines = zipfile.ZipFile(src).read('cross_references.txt').decode('utf-8').splitlines()
by_verse = collections.defaultdict(list)
stats = collections.Counter()
for line in lines[1:]:
    cols = line.split('\t')
    if len(cols) < 3:
        continue
    votes = int(cols[2])
    if votes <= 0:
        stats['low_votes'] += 1
        continue
    a, b = convert(cols[0]), convert(cols[1])
    if not a or not b:
        stats['invalid'] += 1
        continue
    by_verse[a].append((votes, b))

merged = {}
for k, refs in by_verse.items():
    seen, out = set(), []
    for _, r in sorted(refs, key=lambda x: -x[0]):
        if r != k and r not in seen:
            seen.add(r)
            out.append(r)
    merged[k] = out[:MAX_PER_VERSE]

with open(OUT, 'w', encoding='utf-8', newline='\n') as f:
    json.dump(merged, f, ensure_ascii=False, separators=(',', ':'))

print(f'verses={len(merged)} refs={sum(map(len, merged.values()))} '
      f'low_votes={stats["low_votes"]} invalid={stats["invalid"]}')
print(f'wrote {OUT.name} ({OUT.stat().st_size // 1024} KB)')
print('sample genesis:1:1', merged.get('genesis:1:1', [])[:5])
print('sample john:3:16', merged.get('john:3:16', [])[:5])
