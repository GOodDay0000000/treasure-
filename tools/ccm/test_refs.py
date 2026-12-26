"""build_ccm_feed.find_refs 시험: 영상 설명에 뚜렷하게 적힌 구절만 잡고, 시각·곡 길이·다른 낱말은 잡지 않는다.

실행: python tools/ccm/test_refs.py   (틀린 것이 있으면 1로 끝남)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_ccm_feed import find_refs, valid_ref, recheck  # noqa: E402

try:
    sys.stdout.reconfigure(encoding='utf-8')
except Exception:
    pass


def R(book, ch, v1=None, v2=None):
    r = {'book': book, 'ch': ch}
    if v1 is not None:
        r['v1'] = v1
    if v2 is not None:
        r['v2'] = v2
    return r


CASES = [
    # ── 잡아야 하는 것 ──
    ('시편 23편', [R('psalms', 23)]),
    ('시편 139편 말씀으로 지은 곡입니다', [R('psalms', 139)]),
    ('이사야 40:31', [R('isaiah', 40, 31)]),
    ('이사야 40장 31절 말씀', [R('isaiah', 40, 31)]),
    ('요한복음 3:16-18', [R('john', 3, 16, 18)]),
    ('오늘 묵상한 말씀은 로마서 8장 38절~39절입니다', [R('romans', 8, 38, 39)]),
    ('사 40:31', [R('isaiah', 40, 31)]),
    # 요일·흔한 낱말과 같은 약어가 줄 맨 앞에 홀로 있으면 받지 않는다
    ('모임 안내\n수 7:20\n금 8:00', []),
    ('약 3:16', []),
    ('나 3:16 너', []),
    ('수 1:9 강하고 담대하라', [R('joshua', 1, 9)]),
    ('시 23:1 여호와는 나의 목자시니', [R('psalms', 23, 1)]),
    ('(사 40:31)', [R('isaiah', 40, 31)]),
    ('요일 4:19', [R('1john', 4, 19)]),
    ('우리가 사랑함은 그가 먼저 우리를 사랑하셨음이라 (요일 4:19)', [R('1john', 4, 19)]),
    ('아가 2:10', [R('songofsolomon', 2, 10)]),
    ('아가서 2:10', [R('songofsolomon', 2, 10)]),
    ('아가서 2장', [R('songofsolomon', 2)]),
    ('시 23:1 여호와는 나의 목자시니', [R('psalms', 23, 1)]),
    ('시편 23:1 여호와는 나의 목자시니\n시 23:6 나의 평생에', [R('psalms', 23, 1), R('psalms', 23, 6)]),
    ('말씀: 시 108:1-3, 시 35:27', [R('psalms', 108, 1, 3), R('psalms', 35, 27)]),
    ('본문 말씀 고후 5:17', [R('2corinthians', 5, 17)]),
    ('고린도후서 5장', [R('2corinthians', 5)]),
    ('새벽 날개 치며 바다 끝에 가서 거할지라도 (시 139:9)', [R('psalms', 139, 9)]),
    ('요한계시록 21:4 / 계 21:4', [R('revelation', 21, 4)]),
    ('시편 16편\n시편 16:5-6', [R('psalms', 16, 5, 6)]),
    ('[빌 4:13] 내게 능력 주시는 자 안에서', [R('philippians', 4, 13)]),
    ('Lyrics based on 미가 6:8', [R('micah', 6, 8)]),
    ('- 롬 8:28', [R('romans', 8, 28)]),
    # ── 잡으면 안 되는 것 ──
    ('오후 2:30', []),
    ('다시 3:16', []),
    ('01 다시 3:45', []),
    ('찬양 다시 7:30부터', []),
    ('다시 1편', []),
    ('MR 4:30', []),
    ('MR 사 4:30', []),
    ('수 7:30', []),                      # 여호수아 7장은 26절까지
    ('매주 수 7:30 수요예배', []),
    ('매주 수 7:20 수요예배', []),         # 있는 절이어도 모임 시각
    ('수요예배 (수 7:20)', []),
    ('집회 일시 7:30 PM', []),
    ('주일 2부 예배 일시 11:30', []),
    ('약 3:30 길이의 영상', []),
    ('약 3:16 길이의 영상', []),
    ('장미가 3편', []),
    ('우리 아가 2:10', []),
    ('1. 주의 사랑 4:32\n2. 은혜 아니면 5:10', []),
    ('러닝타임 1:23:45', []),
    ('00:00 Intro\n03:16 시작\n07:30 다시', []),
    ('시 7:30 PM', []),
    ('시 7:05', []),                      # 앞에 0이 붙은 분
    ('사 4:30', []),                      # 이사야 4장은 6절까지
    ('시편 151편', []),                   # 없는 장
    ('요한복음 3:99', []),                # 없는 절
    ('요한복음 3:16-99', []),             # 범위 끝이 없는 절 → 통째로 버림
    ('금요일 7:30 / 토요일 4:19', []),     # '요일'은 요한일서가 아님
    ('수요일 4:19 모임', []),
    ('저녁 시 7:10 기도회', []),
    ('1부 시 9:00 2부 시 11:00', []),
    ('Vocal 김다시 3:16', []),
]


def main():
    bad = 0
    for text, want in CASES:
        got = find_refs(text)
        if got != want:
            bad += 1
            print('FAIL', repr(text), '\n   want', want, '\n   got ', got)
    # 저장된 refs 다시 검사: 없는 절·겹친 것은 빠지고 맞는 것은 그대로
    items = [{'id': 'a', 'refs': [R('psalms', 7, 30), R('psalms', 23, 1), R('psalms', 23, 1), R('psalms', 23)]},
             {'id': 'b', 'refs': [R('psalms', 16)]},
             {'id': 'c', 'refs': [R('joshua', 7, 30), R('nobook', 1)]}]
    changed = recheck(items)
    if items[0]['refs'] != [R('psalms', 23, 1)] or items[1]['refs'] != [R('psalms', 16)] or items[2]['refs'] != [] \
            or [c[0] for c in changed] != ['a', 'c']:
        bad += 1
        print('FAIL recheck', items, changed)
    if valid_ref(R('psalms', 7, 30)) or not valid_ref(R('psalms', 7, 17)) or not valid_ref(R('john', 3, 16, 16)):
        bad += 1
        print('FAIL valid_ref')
    print(f'{len(CASES)} cases, {bad} failed')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
