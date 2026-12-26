# -*- coding: utf-8 -*-
"""和合本(chiun) 자료에서 말씀이 아닌 자리 표시만 든 절 71곳을 빈 절('')로 바꾼다.
자리 표시는 두 가지였다: 'a' 한 글자(69곳)와 '併入上節'(= 앞 절에 합침, 창 24:30 · 레 3:15 두 곳).

왜: 和合本은 여러 곳에서 두 절(시 8:6–8은 세 절)을 한 문장으로 이어 옮겼다.
    이 자료는 그 문장을 앞 절에 싣고 뒤 절 자리에는 'a'(두 곳은 '併入上節')를 넣어 두었다.
    자리 표시는 말씀이 아닌데 본문 화면에 말씀처럼 보였다.
    앱에서 빈 절('')은 '앞뒤 절에 포함' 안내로 보이고 복사·카드·듣기에서 건너뛴다.

어떻게 확인했나 (2026-12-26): 71곳 모두 앞뒤 절을 KJV·개역한글의 같은 절과 나란히 읽었다.
    71곳 모두 '바로 앞에 글이 든 절'에 그 절의 내용이 들어 있었다 (뒤 절에 합쳐진 곳은 없음).
    아래 표의 '근거'는 그 앞 절에 실제로 들어 있는 和合本 구절(자료에 있는 글 그대로)이고,
    '이유'는 그 구절이 KJV의 어느 말에 해당하는지다.
    스크립트는 근거 구절이 정말 그 절에 있는지 검사한 뒤에만 바꾼다.

    '併入上節' 두 곳은 한자로 적혀 있어 '한자 없는 절' 검사에 걸리지 않았다 (재검토에서 찾음).
    그래서 끝의 전체 검사는 자리 표시 글(PLACEHOLDERS)과 '併入'이 든 절도 찾는다.

하지 않는 것: 和合本 본문을 새로 적거나 절 사이로 글을 옮기지 않는다. 자리 표시 → '' 만 한다.

쓰기:  python -I tools/bible_check/fix_chiun_placeholders.py          (고침, 여러 번 돌려도 같음)
       python -I tools/bible_check/fix_chiun_placeholders.py --check  (고치지 않고 검사만)
함께 고친 곳: lib/services/verse_numbering.dart 의 _chiun 표 (이 표와 같은 자리),
       test/content_chiun_test.dart
"""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
CHIUN = os.path.join(ROOT, 'assets', 'bible', 'chiun')
# 말씀 대신 들어 있던 자리 표시 (자료에 있던 글 그대로)
PLACEHOLDERS = ('a', '併入上節')
# 자리 표시로 보이는 글 — 말씀 안에는 나오지 않는 말
MARKER = re.compile(r'併入|并入')
CJK = re.compile(r'[\u3400-\u9fff]')

# (책, 장, 빈 절로 바꿀 절, 그 말씀이 든 절, 근거 = 그 절에 있는 和合本 구절, 이유 = KJV의 해당 말)
FIXES = [
    ('1chronicles', 4, 18, 17, '米列又娶猶大女子為妻', "KJV 18 'his wife Jehudijah bare Jered … sons of Bithiah the daughter of Pharaoh' 가 17절에 있음"),
    ('1chronicles', 16, 13, 12, '他僕人以色列的後裔', "KJV 13 'O ye seed of Israel his servant' 가 12절 첫머리에 있음"),
    ('1chronicles', 16, 40, 39, '常給耶和華獻燔祭', "KJV 40 'To offer burnt offerings … continually morning and evening' 가 39절에 있음"),
    ('1samuel', 25, 31, 30, '求你記念婢女', "KJV 31 '… then remember thine handmaid' 가 30절에 있음"),
    ('2chronicles', 30, 19, 18, '雖不照著聖所潔淨之禮自潔', "KJV 19 'though he be not cleansed according to the purification of the sanctuary' 가 18절에 있음"),
    ('2samuel', 3, 10, 9, '從但直到別是巴', "KJV 10 '… from Dan even to Beer-sheba' 가 9절에 있음"),
    ('acts', 1, 25, 24, '這位分猶大已經丟棄', "KJV 25 '… from which Judas by transgression fell' 가 24절에 있음"),
    ('acts', 4, 30, 29, '伸出你的手來醫治疾病', "KJV 30 'By stretching forth thine hand to heal' 가 29절에 있음"),
    ('colossians', 2, 21, 20, '不可拿、不可嘗、不可摸', "KJV 21 'Touch not; taste not; handle not' 가 20절에 있음"),
    ('deuteronomy', 4, 33, 32, '在火中說話的聲音', "KJV 33 'the voice of God speaking out of the midst of the fire' 가 32절에 있음"),
    ('deuteronomy', 13, 13, 12, '有些匪類', "KJV 13 'Certain men, the children of Belial …' 가 12절에 있음"),
    ('deuteronomy', 13, 18, 17, '眼中看為正的事', "KJV 18 '… to do that which is right in the eyes of the Lord' 가 17절에 있음"),
    ('deuteronomy', 15, 5, 4, '謹守遵行我今日所吩咐你這一切的命令', "KJV 5 'Only if thou carefully hearken … all these commandments' 가 4절에 있음 (개역한글도 4절에 합침)"),
    ('deuteronomy', 28, 14, 13, '不偏左右', "KJV 14 '… to the right hand, or to the left, to go after other gods' 가 13절에 있음"),
    ('deuteronomy', 28, 59, 58, '至重至久的病', "KJV 59 '… sore sicknesses, and of long continuance' 가 58절에 있음"),
    ('deuteronomy', 29, 11, 10, '劈柴挑水', "KJV 11 '… from the hewer of thy wood unto the drawer of thy water' 가 10절에 있음"),
    ('deuteronomy', 30, 10, 9, '謹守這律法書上所寫的誡命律例', "KJV 10 '… written in this book of the law' 가 9절에 있음 (개역한글도 9절에 합침)"),
    ('ecclesiastes', 7, 28, 27, '一千男子中', "KJV 28 'one man among a thousand have I found' 가 27절에 있음"),
    ('ephesians', 6, 3, 2, '在世長壽', "KJV 3 '… thou mayest live long on the earth' 가 2절에 있음"),
    ('esther', 1, 14, 13, '甲示拿', "KJV 14 'Carshena, Shethar … the seven princes' 가 13절에 있음"),
    ('esther', 8, 12, 11, '亞達月十三日', "KJV 12 '… the thirteenth day of the twelfth month, which is the month Adar' 가 11절에 있음"),
    ('exodus', 38, 15, 14, '在門的左右各有帷子十五肘', "KJV 15 '… on this hand and that hand, were hangings of fifteen cubits' 가 14절에 있음"),
    ('ezekiel', 16, 57, 56, '非利士的眾女', "KJV 57 '… the daughters of the Philistines, which despise thee' 가 56절에 있음"),
    ('ezekiel', 18, 11, 10, '玷污鄰舍的妻', "KJV 11 '… and defiled his neighbour's wife' 가 10절에 있음"),
    ('ezekiel', 39, 27, 26, '從仇敵之地召來', "KJV 27 '… gathered them out of their enemies' lands' 가 26절에 있음"),
    # 창 24:29–30: 자리 표시가 '併入上節'. 和合本 29절이 KJV 29·30을 한 문장으로 옮김
    ('genesis', 24, 30, 29, '看見金環', "KJV 30 'when he saw the earring and bracelets upon his sister's hands … he stood by the camels at the well' 가 29절에 있음"),
    ('hosea', 12, 5, 4, '耶和華是他可記念的名', "KJV 5 '… the Lord is his memorial' 가 4절에 있음"),
    ('isaiah', 4, 4, 3, '焚燒的靈', "KJV 4 '… by the spirit of judgment, and by the spirit of burning' 가 3절 첫머리에 있음"),
    ('isaiah', 65, 7, 6, '在山上燒香', "KJV 7 '… burned incense upon the mountains' 가 6절에 있음"),
    ('jeremiah', 34, 9, 8, '希伯來的僕人和婢女', "KJV 9 '… his manservant … his maidservant, being an Hebrew' 가 8절에 있음"),
    ('jeremiah', 34, 19, 18, '猶大的首領、耶路撒冷的首領、太監、祭司', "KJV 19 'The princes of Judah … the eunuchs, and the priests' 가 18절에 있음"),
    ('jeremiah', 43, 6, 5, '尼利亞的兒子巴錄', "KJV 6 '… and Baruch the son of Neriah' 가 5절에 있음"),
    ('job', 10, 21, 20, '死蔭之地', "KJV 21 '… the land of darkness and the shadow of death' 가 20절에 있음"),
    ('job', 38, 38, 37, '土塊緊緊結連', "KJV 38 '… the clods cleave fast together' 가 37절에 있음"),
    ('job', 38, 40, 39, '在洞中蹲伏', "KJV 40 'When they couch in their dens' 가 39절에 있음"),
    ('joshua', 3, 11, 10, '普天下主的約櫃', "KJV 11 'the ark of the covenant of the Lord of all the earth' 가 10절에 있음"),
    ('joshua', 21, 10, 9, '拈出頭一鬮', "KJV 10 '… for theirs was the first lot' 가 9절에 있음"),
    ('judges', 20, 28, 27, '非尼哈', "KJV 28 'And Phinehas … Go up; for to morrow I will deliver them' 가 27절에 있음"),
    # 레 3:14–15: 자리 표시가 '併入上節'
    ('leviticus', 3, 15, 14, '兩個腰子和腰子上的脂油', "KJV 15 'And the two kidneys, and the fat that is upon them … it shall he take away' 가 14절에 있음"),
    ('luke', 1, 2, 1, '從起初親眼看見', "KJV 2 '… which from the beginning were eyewitnesses' 가 1절에 있음"),
    ('luke', 2, 35, 34, '被刀刺透', "KJV 35 'a sword shall pierce through thy own soul also' 가 34절에 있음"),
    ('luke', 21, 30, 29, '夏天近了', "KJV 30 '… summer is now nigh at hand' 가 29절에 있음"),
    ('nehemiah', 12, 29, 28, '迦巴和押瑪弗', "KJV 29 '… out of the fields of Geba and Azmaveth' 가 28절에 있음"),
    # 민수기 1장: 지파마다 KJV 두 절(센 사람 + 그 수)을 和合本은 한 문장으로 옮김 — 수가 앞 절에 있음
    ('numbers', 1, 21, 20, '四萬六千五百名', "KJV 21 르우벤 'forty and six thousand and five hundred' 가 20절에 있음"),
    ('numbers', 1, 23, 22, '五萬九千三百名', "KJV 23 시므온 'fifty and nine thousand and three hundred' 가 22절에 있음"),
    ('numbers', 1, 25, 24, '四萬五千六百五十名', "KJV 25 갓 'forty and five thousand six hundred and fifty' 가 24절에 있음"),
    ('numbers', 1, 27, 26, '七萬四千六百名', "KJV 27 유다 'threescore and fourteen thousand and six hundred' 가 26절에 있음"),
    ('numbers', 1, 29, 28, '五萬四千四百名', "KJV 29 잇사갈 'fifty and four thousand and four hundred' 가 28절에 있음"),
    ('numbers', 1, 31, 30, '五萬七千四百名', "KJV 31 스불론 'fifty and seven thousand and four hundred' 가 30절에 있음"),
    ('numbers', 1, 33, 32, '四萬零五百名', "KJV 33 에브라임 'forty thousand and five hundred' 가 32절에 있음"),
    ('numbers', 1, 35, 34, '三萬二千二百名', "KJV 35 므낫세 'thirty and two thousand and two hundred' 가 34절에 있음"),
    ('numbers', 1, 37, 36, '三萬五千四百名', "KJV 37 베냐민 'thirty and five thousand and four hundred' 가 36절에 있음"),
    ('numbers', 1, 39, 38, '六萬二千七百名', "KJV 39 단 'threescore and two thousand and seven hundred' 가 38절에 있음"),
    ('numbers', 1, 41, 40, '四萬一千五百名', "KJV 41 아셀 'forty and one thousand and five hundred' 가 40절에 있음"),
    ('numbers', 1, 43, 42, '五萬三千四百名', "KJV 43 납달리 'fifty and three thousand and four hundred' 가 42절에 있음"),
    ('numbers', 1, 46, 45, '六十萬零三千五百五十名', "KJV 46 'six hundred thousand and three thousand and five hundred and fifty' 가 45절에 있음"),
    ('numbers', 4, 40, 39, '二千六百三十名', "KJV 40 'two thousand and six hundred and thirty' 가 39절에 있음"),
    ('numbers', 4, 44, 43, '三千二百名', "KJV 44 'three thousand and two hundred' 가 43절에 있음"),
    ('numbers', 4, 48, 47, '八千五百八十名', "KJV 48 'eight thousand and five hundred and fourscore' 가 47절에 있음"),
    ('proverbs', 23, 32, 31, '咬你如蛇', "KJV 32 'At the last it biteth like a serpent' 가 31절에 있음"),
    ('proverbs', 26, 19, 18, '我豈不是戲耍嗎', "KJV 19 '… and saith, Am not I in sport?' 가 18절에 있음"),
    # 시 8:6–8: 세 절이 6절 한 문장
    ('psalms', 8, 7, 6, '一切的牛羊、田野的獸', "KJV 7 'All sheep and oxen, yea, and the beasts of the field' 가 6절에 있음"),
    ('psalms', 8, 8, 6, '空中的鳥、海裡的魚', "KJV 8 'The fowl of the air, and the fish of the sea' 가 6절에 있음 (7절도 빈 절)"),
    ('psalms', 49, 9, 8, '不見朽壞', "KJV 9 '… and not see corruption' 가 8절 첫머리에 있음"),
    ('psalms', 63, 6, 5, '在床上記念你', "KJV 6 'When I remember thee upon my bed' 가 5절 첫머리에 있음"),
    ('psalms', 76, 9, 8, '要救地上一切謙卑的人', "KJV 9 '… to save all the meek of the earth. Selah' 가 8절에 있음"),
    ('psalms', 92, 3, 2, '十弦的樂器', "KJV 3 'Upon an instrument of ten strings' 가 2절 첫머리에 있음"),
    ('psalms', 105, 6, 5, '他僕人亞伯拉罕的後裔', "KJV 6 'O ye seed of Abraham his servant' 가 5절 첫머리에 있음 (개역한글도 5절에 합침)"),
    ('psalms', 116, 19, 18, '在耶路撒冷當中', "KJV 19 '… in the midst of thee, O Jerusalem. Praise ye the Lord' 가 18절에 있음"),
    ('psalms', 135, 2, 1, '站在我們', "KJV 2 'Ye that stand … in the courts of the house of our God' 가 1절에 있음"),
    ('zephaniah', 2, 2, 1, '趁命令沒有發出', "KJV 2 'Before the decree bring forth …' 가 1절에 있음"),
]


def path_of(book, chapter):
    return os.path.join(CHIUN, book, '%d.json' % chapter)


def read(book, chapter):
    with open(path_of(book, chapter), encoding='utf-8', newline='') as f:
        raw = f.read()
    return raw, json.loads(raw)


def dump(verses):
    # 자료의 원래 모양 그대로 (한 줄, 띄어쓰기 없음)
    return json.dumps(verses, ensure_ascii=False, separators=(',', ':'))


def main():
    check_only = '--check' in sys.argv[1:]
    errors = []
    changed = 0
    seen = set()
    by_chapter = {}
    for book, ch, verse, host, proof, why in FIXES:
        key = (book, ch, verse)
        if key in seen:
            errors.append('표에 두 번 있음: %s %d:%d' % key)
        seen.add(key)
        by_chapter.setdefault((book, ch), []).append((verse, host, proof))

    for (book, ch), items in sorted(by_chapter.items()):
        raw, verses = read(book, ch)
        if dump(verses) != raw:
            errors.append('%s %d: 파일 모양이 예상과 다름 (다시 쓰면 다른 글자가 바뀜) — 손대지 않음' % (book, ch))
            continue
        blank = {v for v, _, _ in items}
        ok = True
        for verse, host, proof in items:
            where = '%s %d:%d' % (book, ch, verse)
            if not (1 <= host < verse <= len(verses)):
                errors.append('%s: 절 번호가 맞지 않음' % where)
                ok = False
                continue
            if verses[verse - 1] != '' and verses[verse - 1] not in PLACEHOLDERS:
                errors.append('%s: 자리 표시도 빈 절도 아님 → %r' % (where, verses[verse - 1][:20]))
                ok = False
            if not CJK.search(verses[host - 1]):
                errors.append('%s: 말씀이 든 절(%d)에 글이 없음' % (where, host))
                ok = False
            elif proof not in verses[host - 1]:
                errors.append('%s: 근거 구절이 %d절에 없음 (%s)' % (where, host, proof))
                ok = False
            # 말씀이 든 절과 빈 절 사이는 모두 이 표의 빈 절이어야 한다
            for between in range(host + 1, verse):
                if between not in blank:
                    errors.append('%s: %d절이 사이에 끼어 있음' % (where, between))
                    ok = False
        if not ok:
            continue
        new = list(verses)
        for verse, _, _ in items:
            if new[verse - 1] in PLACEHOLDERS:
                new[verse - 1] = ''
                changed += 1
        if new != verses and not check_only:
            with open(path_of(book, ch), 'w', encoding='utf-8', newline='') as f:
                f.write(dump(new))

    # 전체 검사: 한자가 없는 절·자리 표시 글은 없고(빈 절뿐), 빈 절은 이 표와 똑같다
    empties, odd, total = set(), [], 0
    for book in sorted(os.listdir(CHIUN)):
        folder = os.path.join(CHIUN, book)
        if not os.path.isdir(folder):
            continue
        for name in os.listdir(folder):
            if not name.endswith('.json'):
                continue
            ch = int(name[:-5])
            _, verses = read(book, ch)
            for i, text in enumerate(verses):
                total += 1
                if text == '':
                    empties.add((book, ch, i + 1))
                elif not CJK.search(text) or text in PLACEHOLDERS or MARKER.search(text):
                    odd.append((book, ch, i + 1, text))
    pending = [o for o in odd if o[:3] in seen and o[3] in PLACEHOLDERS]
    stray = [o for o in odd if o not in pending]
    for book, ch, verse, text in stray:
        errors.append('%s %d:%d: 말씀이 아닌 글 %r (표에 없음)' % (book, ch, verse, text[:20]))
    if not check_only or not pending:
        for key in sorted(empties - seen):
            errors.append('%s %d:%d: 표에 없는 빈 절' % key)
        for key in sorted(seen - empties):
            errors.append('%s %d:%d: 표에 있는데 빈 절이 아님' % key)

    print('和合本 %d절 · 표 %d곳 · 이번에 바꾼 절 %d%s · 빈 절 %d · 아직 자리 표시인 절 %d'
          % (total, len(FIXES), changed, ' (검사만, 쓰지 않음)' if check_only else '',
             len(empties), len(pending)))
    if errors:
        for e in errors:
            print('오류: ' + e)
        return 1
    if check_only and pending:
        print('고칠 것이 남아 있음 — --check 없이 돌리세요')
        return 1
    print('이상 없음')
    return 0


if __name__ == '__main__':
    sys.exit(main())
