# 오늘의 말씀 목록 → assets/data/daily_verses.json
# 널리 사랑받는 절만 고른다. 풀이는 붙이지 않고 개역한글 본문 그대로 보여 준다.
# 실행하면 장·절이 정말 있는지, 빈 절이 아닌지 검사한다:  python tools/news/build_daily_verses.py
import json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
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
out, bad = [], []
for ref in REFS.replace('\n', '|').split('|'):
    ref = ref.strip()
    if not ref: continue
    book, cv = ref.split(' '); ch, vs = cv.split(':')
    v1, v2 = (vs.split('-') + [vs])[:2] if '-' in vs else (vs, vs)
    ch, v1, v2 = int(ch), int(v1), int(v2)
    f = ROOT / 'assets/bible/korv' / book / f'{ch}.json'
    try:
        verses = json.loads(f.read_text(encoding='utf-8'))
        text = ' '.join(str(verses[i - 1]).strip() for i in range(v1, v2 + 1))
        assert all(str(verses[i - 1]).strip() for i in range(v1, v2 + 1)) and len(text) <= 230
    except Exception as e:
        bad.append((ref, repr(e))); continue
    out.append({'book': book, 'ch': ch, 'v1': v1, 'v2': v2})
if bad or len({json.dumps(o) for o in out}) != len(out):
    print('문제:', bad or '겹치는 절'); sys.exit(1)
(ROOT / 'assets/data/daily_verses.json').write_text(json.dumps(out, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
print(len(out), '절')
