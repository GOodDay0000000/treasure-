"""
주석이 있는 장 목록을 한 파일로 모은다 → assets/data/commentary/index.json
장 선택 화면에서 '주석 있는 장' 점 표시에 쓴다 (장 파일을 하나하나 열지 않으려고).
주석 파일을 다시 만들거나 늘린 뒤에 실행: python tools/build_commentary_index.py
"""
import json, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent
BASE = ROOT / 'assets' / 'data' / 'commentary'
index = {}
for book in sorted(p for p in BASE.iterdir() if p.is_dir()):
    chapters = sorted(int(f.stem) for f in book.glob('*.json'))
    if chapters:
        index[book.name] = chapters
(BASE / 'index.json').write_text(json.dumps(index, separators=(',', ':')), encoding='utf-8')
print(len(index), 'books,', sum(map(len, index.values())), 'chapters')
