"""찬송 영상 고르기 결과(videos_part*.json)를 앱 에셋 assets/data/hymn_videos.json으로 합친다.

videos_part*.json: [{"n", "ko", "video_id", "title", "channel", "note"}] — 사람이 검토하는 원본
hymn_videos.json: {"568": "videoId", ...} — 앱이 읽는 것 (영상 id만)

영상은 유튜브 공식 임베드 플레이어로 틀기만 한다 (oEmbed로 임베드 허용 확인한 것만).
실행: python tools/hymns/merge_videos.py
"""
import glob
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, 'assets', 'data', 'hymn_videos.json')
ID = re.compile(r'^[A-Za-z0-9_-]{11}$')
# 쓰지 않는 채널 (2026-12-12 이단성 검토, tools/hymns/channel_review.md)
BLOCKED = {'kichaji', 'gamlamsan'}


def main():
    hymns = {h['n'] for h in json.load(open(os.path.join(ROOT, 'assets', 'data', 'hymns.json'), encoding='utf-8'))}
    out, missing, bad = {}, [], []
    for path in sorted(glob.glob(os.path.join(HERE, 'videos_part*.json'))):
        for e in json.load(open(path, encoding='utf-8')):
            n, vid = e['n'], e.get('video_id')
            if n not in hymns:
                bad.append((n, 'not in hymns.json'))
            elif e.get('channel') in BLOCKED:
                bad.append((n, 'blocked channel ' + e['channel']))
            elif not vid:
                missing.append(n)
            elif not ID.match(vid):
                bad.append((n, vid))
            else:
                out[str(n)] = vid
    json.dump(dict(sorted(out.items(), key=lambda kv: int(kv[0]))), open(OUT, 'w', encoding='utf-8'),
              ensure_ascii=False, indent=0)
    print(f'videos {len(out)} / hymns {len(hymns)}, missing {len(missing)}: {missing}')
    if bad:
        print('bad:', bad)
    dup = {}
    for n, v in out.items():
        dup.setdefault(v, []).append(n)
    dups = {v: ns for v, ns in dup.items() if len(ns) > 1}
    if dups:
        print('same video for several hymns:', dups)


if __name__ == '__main__':
    main()
