"""
교부 주석이 없는 장을 매튜 헨리 주석으로 채운다.

원본: Matthew Henry, Commentary on the Whole Bible (1706–1721) — 공개 도메인
      bible.helloao.org API (/api/c/matthew-henry/{BOOK}/{ch}.json, Public Domain Mark 1.0)
사용: python tools/build_commentary_mh.py <받아 둔 raw 폴더> <번역 묶음 폴더>
  <raw>/{bookKey}/{ch}.json : API 응답 그대로
  - 이미 주석 파일이 있는 장은 건드리지 않는다 (교부 주석 우선)
  - assets/data/commentary/{book}/{ch}.json 을 영문(원문 발췌)으로 만든다
  - <번역 묶음 폴더>/in/NN.json 에 번역 의뢰 원문을 쓴다 (merge_commentary_ko.py 형식)

헨리 주석은 '단락 시작 절' 기준으로 나뉘어 있다 → 다음 단락 시작 전까지를 범위 키로 ("1-12").
앱에는 원문을 단락마다 앞부분만 (문장 경계로 약 800자) 넣는다. 한글 요약은 단락 전체(앞 3,000자)와
장 개요를 보고 쓴다.
"""
import json, os, re, sys, pathlib

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
ROOT = pathlib.Path(__file__).resolve().parent.parent
COMMENTARY = ROOT / 'assets' / 'data' / 'commentary'
KORV = ROOT / 'assets' / 'bible' / 'korv'
SOURCE = 'Matthew Henry — Commentary on the Whole Bible (1706–1721), public domain'
BY = 'Matthew Henry|Commentary on the Whole Bible'
EXCERPT = 800
FOR_SUMMARY = 3000
BATCH = 30

raw_dir = pathlib.Path(sys.argv[1])
batch_dir = pathlib.Path(sys.argv[2])
(batch_dir / 'in').mkdir(parents=True, exist_ok=True)
(batch_dir / 'out').mkdir(parents=True, exist_ok=True)


def clean(t):
    if isinstance(t, list):
        t = '\n'.join(str(x) for x in t)
    t = re.sub(r'[ \t]+', ' ', str(t)).strip()
    return re.sub(r'\n{3,}', '\n\n', t)


def cut(t, n):
    """n자 근처의 문장 끝에서 자른다."""
    if len(t) <= n:
        return t
    head = t[:n]
    m = max(head.rfind('. '), head.rfind('? '), head.rfind('! '), head.rfind('.\n'))
    return (head[:m + 1] if m > n * 0.5 else head.rstrip()) + ' …'


requests, written = [], 0
for book_dir in sorted(raw_dir.iterdir()):
    book = book_dir.name
    for f in sorted(book_dir.glob('*.json'), key=lambda p: int(p.stem)):
        ch = int(f.stem)
        dst = COMMENTARY / book / f'{ch}.json'
        if dst.exists():
            continue
        nverses = len(json.load(open(KORV / book / f'{ch}.json', encoding='utf-8')))
        chap = json.load(open(f, encoding='utf-8'))['chapter']
        intro = clean(chap.get('introduction') or '')
        secs = []
        for it in chap['content']:
            if it.get('type') != 'verse':
                continue
            start = int(it['number'])
            text = clean(it['content'])
            # 같은 시작 절이 두 번 나오면 뒤엣것은 다른 장 내용이다 (겔 40장 끝에 48장 단락) → 버림
            if 1 <= start <= nverses and text and all(s != start for s, _ in secs):
                secs.append((start, text))
        secs.sort()
        # 단락 없이 개요만 있는 장(민 32–35, 수 22–23)은 원본에서 개요가 한 장씩 밀려 있다
        # (민 32장 자리에 33장 개요 등) → 틀린 장 내용을 보여 주느니 비워 둔다.
        if not secs:
            continue
        verses, attributions = {}, {}
        for i, (start, text) in enumerate(secs):
            end = secs[i + 1][0] - 1 if i + 1 < len(secs) else nverses
            key = str(start) if end <= start else f'{start}-{end}'
            verses[key] = cut(text, EXCERPT)
            attributions[key] = BY
            requests.append({
                'key': f'{book}/{ch}/{key}',
                'ref': f'{book} {ch}:{key}',
                'by': 'Matthew Henry',
                'outline': cut(intro, 1200),
                'text': cut(text, FOR_SUMMARY),
            })
        dst.parent.mkdir(parents=True, exist_ok=True)
        with open(dst, 'w', encoding='utf-8', newline='\n') as out:
            json.dump({'book': book, 'chapter': ch, 'source': SOURCE,
                       'verses': verses, 'attributions': attributions},
                      out, ensure_ascii=False, separators=(',', ':'))
        written += 1

for n in range(0, len(requests), BATCH):
    p = batch_dir / 'in' / f'{n // BATCH:02d}.json'
    json.dump(requests[n:n + BATCH], open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('chapters written', written, '; sections', len(requests), '; batches', (len(requests) + BATCH - 1) // BATCH)
