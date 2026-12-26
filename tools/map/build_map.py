# -*- coding: utf-8 -*-
"""성경 지도 자료 만들기 → assets/data/map_places.json, assets/data/map_land.json

  python tools/map/build_map.py <받아 둔 폴더>

받아 둘 것 (앱에 넣지 않고 이 도구만 읽는다):
  ancient.jsonl                           OpenBible.info Bible Geocoding Data (CC BY 4.0)
      https://github.com/openbibleinfo/Bible-Geocoding-Data  data/ancient.jsonl
  ne_10m_land.geojson · ne_10m_lakes.geojson · ne_10m_rivers_lake_centerlines.geojson
      Natural Earth (공개 도메인)  https://github.com/nvkelso/natural-earth-vector  geojson/

원칙
  - 자리는 OpenBible 자료의 으뜸 후보(가장 점수 높은 곳)를 그대로 쓴다. 손으로 좌표를 적지 않는다
    (넓은 땅 이름표 '애굽'·'갈릴리' 둘만 예외 — AT 참고).
  - 점수 700 이상만 그냥 찍고, 400~699는 '추정 위치'로 표시, 400 미만은 넣지 않는다.
  - 한글 이름은 개역한글 표기 — 그 곳이 나오는 절의 본문에 그 이름이 실제로 있는지 검사한다.
  - 설명 글은 쓰지 않는다. 앱은 그 곳이 나오는 절을 본문 그대로 보여 준다.
  - 한두 글자 이름은 다른 낱말의 끝소리로 걸리지 않게 낱말 첫머리에 있을 때만 센다 (name_in).
  - 자료가 그 곳으로 꼽았어도 그 곳을 가리키지 않는 절은 EXCLUDE에 적어 뺀다 (비유·하늘의 것·다른 이름).
  - 'count'는 개역한글 본문에서 검사를 통과한 절 수다 (화면이 '성경에 n절'이라 말하므로).
"""
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BIBLE = ROOT / 'assets' / 'bible' / 'korv'
OUT_PLACES = ROOT / 'assets' / 'data' / 'map_places.json'
OUT_LAND = ROOT / 'assets' / 'data' / 'map_land.json'
OUT_CHAPTERS = ROOT / 'assets' / 'data' / 'map_chapters.json'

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

# 지도 범위 (경도 서·동, 위도 남·북)
W, E, S, N = 8.0, 52.0, 6.0, 54.0  # 세로로 긴 폰 화면을 채우게 위아래를 넉넉히

# (한글 이름, OpenBible friendly_id, 단계 1~3, 본문에서 찾을 말(없으면 이름))
# 단계 1 = 멀리서도 보임, 2 = 조금 당기면, 3 = 가까이서
PLACES = [
    # ── 이스라엘 땅
    ('예루살렘', 'Jerusalem', 1, None),
    ('베들레헴', 'Bethlehem 1', 2, None),
    ('나사렛', 'Nazareth', 2, None),
    ('가버나움', 'Capernaum', 2, None),
    ('여리고', 'Jericho 1', 2, None),
    ('헤브론', 'Hebron', 2, None),
    ('브엘세바', 'Beersheba 1', 2, None),
    ('벧엘', 'Bethel 1', 3, None),
    ('세겜', 'Shechem', 2, None),
    ('사마리아', 'Samaria 1', 2, None),
    ('실로', 'Shiloh', 3, None),
    ('길갈', 'Gilgal 1', 3, None),
    ('기브온', 'Gibeon', 3, None),
    ('욥바', 'Joppa', 2, None),
    ('가이사랴', 'Caesarea', 2, None),
    ('가이사랴 빌립보', 'Caesarea Philippi', 3, None),
    ('가나', 'Cana', 3, None),
    ('벳새다', 'Bethsaida 1', 3, None),
    ('베다니', 'Bethany 1', 3, None),
    ('디베랴', 'Tiberias', 3, None),
    ('나인', 'Nain', 3, None),
    ('수가', 'Sychar', 3, None),
    ('므깃도', 'Megiddo', 3, None),
    ('이스르엘', 'Jezreel 2', 3, None),
    ('벧산', 'Beth-shan', 3, None),
    ('수넴', 'Shunem', 3, None),
    ('단', 'Dan', 2, None),
    ('하솔', 'Hazor 1', 3, None),
    ('미스바', 'Mizpah 3', 3, None),
    ('라마', 'Ramah 1', 3, None),
    ('아이', 'Ai 1', 3, None),
    ('기럇여아림', 'Kiriath-jearim', 3, None),
    ('벧세메스', 'Beth-shemesh 1', 3, None),
    ('소라', 'Zorah', 3, None),
    ('게셀', 'Gezer', 3, None),
    ('라기스', 'Lachish', 3, None),
    ('아둘람', 'Adullam', 3, None),
    ('드고아', 'Tekoa', 3, None),
    ('엔게디', 'Engedi', 3, None),
    ('디르사', 'Tirzah', 3, None),
    ('가사', 'Gaza', 2, None),
    ('아스글론', 'Ashkelon', 3, None),
    ('아스돗', 'Ashdod', 3, None),
    ('에그론', 'Ekron', 3, None),
    ('가드', 'Gath 1', 3, None),
    ('룻다', 'Lod', 3, None),
    ('돌레마이', 'Ptolemais', 3, None),
    ('두로', 'Tyre', 2, None),
    ('시돈', 'Sidon', 2, None),
    ('사르밧', 'Zarephath', 3, None),
    ('다메섹', 'Damascus', 1, None),
    # 요단 동편
    ('랍바', 'Rabbah 1', 3, None),
    ('헤스본', 'Heshbon', 3, None),
    ('디본', 'Dibon 1', 3, None),
    ('메드바', 'Medeba', 3, None),
    ('길르앗 라못', 'Ramoth-gilead', 3, None),
    ('야베스 길르앗', 'Jabesh-gilead', 3, '야베스'),
    ('마하나임', 'Mahanaim', 3, None),
    ('거라사', 'Gerasa', 3, None),
    # 야곱의 길에 나오는 곳 (창세기 32–33장 표기 그대로)
    ('브니엘', 'Penuel', 3, None),
    ('숙곳', 'Succoth 1', 3, None),
    # 산·물
    ('갈멜 산', 'Mount Carmel', 2, '갈멜'),
    ('다볼 산', 'Mount Tabor', 3, '다볼'),
    ('헤르몬 산', 'Mount Hermon', 2, '헤르몬'),
    ('느보 산', 'Mount Nebo', 3, '느보'),
    ('길보아 산', 'Mount Gilboa', 3, '길보아'),
    ('에발 산', 'Mount Ebal', 3, '에발'),
    ('그리심 산', 'Mount Gerizim', 3, '그리심'),
    ('감람산', 'Mount of Olives', 3, '감람'),
    ('갈릴리 바다', 'Sea of Galilee', 2, '갈릴리'),
    ('염해', 'Salt Sea', 2, None),
    ('시내 산', 'Mount Sinai', 1, '시내'),
    # ── 애굽·광야
    ('가데스 바네아', 'Kadesh-barnea', 2, '가데스'),
    ('고센', 'Goshen 1', 2, None),
    ('놉', 'Memphis', 2, None),
    ('소안', 'Zoan', 3, None),
    ('다바네스', 'Tahpanhes', 3, None),
    ('알렉산드리아', 'Alexandria', 2, None),
    # 출애굽 길에 나오는 곳 (민수기 33장 표기 그대로)
    ('라암셋', 'Rameses', 3, None),
    ('엘림', 'Elim', 3, None),
    ('기브롯핫다아와', 'Kibroth-hattaavah', 3, None),
    ('하세롯', 'Hazeroth', 3, None),
    ('부논', 'Punon', 3, None),
    ('이예아바림', 'Iye-abarim', 3, None),
    ('벧여시못', 'Beth-jeshimoth', 3, None),
    ('아벨싯딤', 'Abel-shittim', 3, None),
    ('구레네', 'Cyrene', 2, None),
    # ── 메소보다미아·바사
    ('바벨론', 'Babylon 1', 1, None),
    ('니느웨', 'Nineveh', 1, None),
    ('우르', 'Ur 1', 2, None),
    ('하란', 'Haran', 2, None),
    ('수산', 'Susa', 2, None),
    ('갈그미스', 'Carchemish', 3, None),
    ('하맛', 'Hamath 1', 3, None),
    ('립나', 'Riblah 1', 3, None),
    ('다드몰', 'Tadmor', 3, None),
    ('악메다', 'Ecbatana', 3, None),
    # ── 사도행전·서신·계시록
    ('안디옥', 'Antioch 1', 1, None),
    ('실루기아', 'Seleucia', 3, None),
    ('다소', 'Tarsus', 2, None),
    ('비시디아 안디옥', 'Antioch 2', 3, '안디옥'),
    ('이고니온', 'Iconium', 3, None),
    ('루스드라', 'Lystra', 3, None),
    ('더베', 'Derbe', 3, None),
    ('버가', 'Perga', 3, None),
    ('앗달리아', 'Attalia', 3, None),
    ('무라', 'Myra', 3, None),
    ('에베소', 'Ephesus', 1, None),
    ('서머나', 'Smyrna', 3, None),
    ('버가모', 'Pergamum', 3, None),
    ('두아디라', 'Thyatira', 3, None),
    ('사데', 'Sardis', 3, None),
    ('빌라델비아', 'Philadelphia', 3, None),
    ('라오디게아', 'Laodicea', 3, None),
    ('골로새', 'Colossae', 3, None),
    ('히에라볼리', 'Hierapolis', 3, None),
    ('밀레도', 'Miletus', 3, None),
    ('드로아', 'Troas', 2, None),
    ('앗소', 'Assos', 3, None),
    ('밧모', 'Patmos', 2, None),
    ('빌립보', 'Philippi', 2, None),
    ('네압볼리', 'Neapolis', 3, None),
    ('암비볼리', 'Amphipolis', 3, None),
    ('데살로니가', 'Thessalonica', 2, None),
    ('베뢰아', 'Berea', 3, None),
    ('아덴', 'Athens', 2, None),
    ('고린도', 'Corinth', 2, None),
    ('겐그레아', 'Cenchreae', 3, None),
    ('니고볼리', 'Nicopolis', 3, None),
    ('구브로', 'Cyprus', 2, None),
    ('살라미', 'Salamis', 3, None),
    ('바보', 'Paphos', 3, None),
    ('그레데', 'Crete', 2, None),
    ('미항', 'Fair Havens', 3, None),
    ('멜리데', 'Malta', 2, None),
    ('수라구사', 'Syracuse', 3, None),
    ('레기온', 'Rhegium', 3, None),
    ('보디올', 'Puteoli', 3, None),
    ('로마', 'Rome', 1, None),
]

# 넓은 땅 이름표 (점 없이 글자만). 자리는 자료의 대표 점.
REGIONS = [
    ('갈릴리', 'Galilee 1', 2, None),
    ('데가볼리', 'Decapolis', 3, None),
    ('모압', 'Moab 1', 2, None),
    ('에돔', 'Edom', 2, None),
    ('미디안', 'Midian', 2, None),
    ('마게도냐', 'Macedonia', 2, None),
    ('아가야', 'Achaia', 2, None),
    ('아시아', 'Asia', 2, None),
    ('갈라디아', 'Galatia', 2, None),
    ('갑바도기아', 'Cappadocia', 3, None),
    ('본도', 'Pontus', 3, None),
    ('비두니아', 'Bithynia', 3, None),
    ('브루기아', 'Phrygia', 3, None),
    ('밤빌리아', 'Pamphylia', 3, None),
    ('애굽', 'Egypt', 1, None),
]
# 자료의 대표 점이 한 도시(온)에 찍혀 있어 다른 이름과 겹치는 땅 이름표만 옮긴다 (나일 강 골짜기 가운데)
# 갈릴리는 대표 점이 호수 위라 '갈릴리 바다'와 겹쳐서 호수 서북쪽 산지로 옮김
AT = {'애굽': (30.9, 27.6), '갈릴리': (35.33, 32.98)}

KIND = {'settlement': 'city', 'mountain': 'mount', 'hill': 'mount', 'island': 'island',
        'body of water': 'water', 'region': 'region', 'campsite': 'camp'}

# 자료가 그 곳으로 꼽았지만 그 곳을 가리키지 않는 절 — 세지 않는다
EXCLUDE = {
    '실로': {'Gen.49.10'},  # '실로가 오시기까지' — 성읍이 아니라 오실 분
    '단': {'Ezek.27.19'},  # 개역한글은 '워단' (다른 이름)
    '예루살렘': {'Heb.12.22', 'Rev.3.12', 'Rev.21.2', 'Rev.21.10'},  # 하늘의 예루살렘·새 예루살렘
    '애굽': {'Rev.11.8'},  # '영적으로 하면 … 애굽이라고도 하니' — 다른 성을 빗댄 말
}
# 한두 글자 이름이 다른 말에 붙어 있어도 그 곳이 맞는 절 — 사람이 읽고 넣는다
ALLOW = {
    '벧엘': {'Gen.35.7'},  # '그곳을 엘벧엘이라 불렀으니' — 벧엘에 쌓은 단 (35:6)
}
# 개역한글이 같은 이름으로 적는 다른 곳이 있을 때 곳 창에 보여 주는 한 줄. 본문이 말하는 것만 적는다.
NOTES = {
    '놉': '애굽의 놉(멤피스)이에요. 사무엘상 21장의 제사장 성읍 놉은 다른 곳이에요.',
    '립나': '하맛 땅의 립나(리블라)예요. 여호수아 10장의 유다 성읍 립나는 다른 곳이에요.',
    # 아래는 2026-12-24 검토에서 더함. 줄마다 곁에 근거 절(개역한글 본문)을 적는다 — 본문이 말하지 않는 것은 적지 않는다.
    # 삿 17:7 '유다 베들레헴' · 마 2:1 '유대 베들레헴' / 수 19:10 '스불론 자손을 위하여' 19:15 '이달라와 베들레헴이니'
    '베들레헴': '유다 베들레헴이에요. 여호수아 19:15의 스불론 땅 베들레헴은 다른 곳이에요.',
    # 요 11:18 '베다니는 예루살렘에서 가깝기가 한 오 리쯤' / 요 1:28 '요한의 침례 주던 곳 요단 강 건너편 베다니'
    '베다니': '예루살렘 가까이 있는 베다니예요. 요한복음 1:28의 요단 강 건너편 베다니는 다른 곳이에요.',
    # 왕상 15:22 '베냐민의 게바와 미스바' / 창 31:25 '길르앗산에 장막' 31:49 '또 미스바라 하였으니' /
    # 삿 10:17 '암몬 자손이 … 길르앗에 진 쳤으므로 이스라엘 자손도 모여서 미스바에' 11:29 '길르앗 미스베' /
    # 수 11:3 '미스바 땅 헤르몬 산 아래 히위 사람들'
    '미스바': '베냐민 땅의 미스바예요. 창세기 31장과 사사기 10–11장의 길르앗 미스바, '
              '여호수아 11:3의 헤르몬 산 아래 미스바 땅은 다른 곳이에요.',
    # 수 18:21 '베냐민 자손의 지파가 … 얻은 성읍들' 18:25 '기브온과 라마와 브에롯' /
    # 수 19:24 '아셀 자손' 19:29 '돌아서 라마와 견고한 성읍 두로에' / 19:32 '납달리 자손' 19:36 '아다마와 라마와 하솔' /
    # 19:8 '남방 라마 곧 바알랏 브엘' / 왕하 8:28 '길르앗 라못으로 가서 … 싸우더니' 8:29 '라마에서 아람 사람에게 맞아'
    # (사무엘의 집이 있던 라마 — 삼상 1:19 등 — 는 자료가 이 자리로 꼽지 않았고, 본문만으로는 같은 곳인지 말할 수 없어 적지 않음)
    '라마': '베냐민 땅의 라마예요. 여호수아 19장의 아셀 땅 라마, 납달리 땅 라마, 남방 라마는 다른 곳이에요. '
            '열왕기하 8:29의 라마는 길르앗 라못을 가리켜요.',
    # 창 47:27 '애굽 고센 땅에 거하며' / 수 10:41 '가데스 바네아에서 가사까지와 온 고센 땅을 기브온에 이르기까지' ·
    # 11:16 '산지와 온 남방과 고센 온 땅' / 수 15:20 '유다 자손의 지파가 … 얻은 기업' 15:48 '산지는' 15:51 '고센과 홀론과 길로니'
    '고센': '애굽의 고센 땅이에요. 여호수아 10:41·11:16의 고센 땅과 15:51의 유다 산지 성읍 고센은 다른 곳이에요.',
    # 수 19:32 '납달리 자손' 19:36 '아다마와 라마와 하솔' / 수 15:21 '유다 자손의 지파의 남으로 에돔 경계에 접근한 성읍들'
    # 15:23 '게데스와 하솔과 잇난' 15:25 '그리욧 헤스론 곧 하솔' / 느 11:31 '베냐민 자손은' 11:33 '하솔과 라마와 깃다임' /
    # 렘 49:28 '게달과 하솔 나라들에 대한 말씀이라'
    '하솔': '납달리 땅의 하솔이에요. 여호수아 15장의 유다 남쪽 성읍 하솔, 느헤미야 11:33의 베냐민 자손이 살던 하솔, '
            '예레미야 49:28–33의 게달과 함께 나오는 하솔은 다른 곳이에요.',
    # 왕하 14:11 '유다의 벧세메스' / 수 19:17 '잇사갈 자손' 19:22 '벧 세메스에 미치고' /
    # 삿 1:33 '납달리가 벧세메스 거민과 벧아낫 거민을 쫓아내지 못하고' / 렘 43:13 '애굽 땅 벧세메스의 주상들'
    '벧세메스': '유다의 벧세메스예요. 여호수아 19:22의 잇사갈 땅, 사사기 1:33의 납달리 땅, '
                '예레미야 43:13의 애굽 땅 벧세메스는 다른 곳이에요.',
    # 민 32:34 '갓 자손은 디본과 아다롯과 아로엘' · 렘 48:1 '모압에 대한 말씀이라' 48:18 '디본에 거하는 딸아' /
    # 느 11:25 '유다 자손의 더러는 기럇 아바와 그 촌과 디본과 그 촌과'
    '디본': '모압 땅의 디본이에요. 느헤미야 11:25의 유다 자손이 살던 디본은 다른 곳이에요.',
    # 수 19:17 '잇사갈 자손을 위하여' 19:18 '그 지경 안은 이스르엘과 그술롯과 수넴' /
    # 수 15:20 '유다 자손의 지파가 … 얻은 기업' 15:48 '산지는' 15:55–56 '마온과 갈멜과 십과 윳다와 이스르엘과'
    '이스르엘': '잇사갈 땅의 이스르엘이에요. 여호수아 15:56의 유다 산지 성읍 이스르엘은 다른 곳이에요.',
    # 2026-12-26 야곱의 길에 숙곳을 더하며.
    # 창 33:17 '야곱은 숙곳에 이르러' · 수 13:24 '갓 지파 곧 갓 자손에게' 13:27 '골짜기에 있는 … 숙곳과 사본 … 요단 동편' /
    # 출 12:37 '라암셋에서 발행하여 숙곳에 이르니' · 민 33:5 '라암셋에서 발행하여 숙곳에 진 쳤고'
    '숙곳': '요단 동편의 숙곳이에요. 출애굽기 12:37과 민수기 33:5의 애굽에서 나와 진 친 숙곳은 다른 곳이에요.',
}


def load_ancient(folder):
    out = {}
    for line in open(folder / 'ancient.jsonl', encoding='utf-8'):
        o = json.loads(line)
        out[o['friendly_id']] = o
    return out


def best_point(o):
    """으뜸 후보의 (경도, 위도, 점수, 요즘 이름)"""
    ex = json.loads(o['extra'])
    assoc = ex.get('associations') or []
    if not assoc:
        return None
    top = assoc[0]
    for ident in o['identifications']:
        for r in ident.get('resolutions', []):
            if r.get('modern_basis_id') == top['modern_id'] and r.get('lonlat'):
                lon, lat = map(float, r['lonlat'].split(','))
                return lon, lat, top['score'], top['name']
    return None


_chapters = {}


def verse_text(osis):
    b, c, v = osis.split('.')
    key = (OSIS[b], c)
    if key not in _chapters:
        p = BIBLE / key[0] / f'{c}.json'
        _chapters[key] = json.loads(p.read_text(encoding='utf-8')) if p.exists() else []
    vs = _chapters[key]
    i = int(v) - 1
    return vs[i] if 0 <= i < len(vs) else ''


def is_short(word):
    return ' ' not in word and len(re.sub(r'[^가-힣]', '', word)) <= 2


def name_in(word, text):
    """본문에 그 이름이 있는가. 한두 글자 이름은 바로 앞이 한글이 아닐 때만 (절 처음·띄어쓰기·문장 부호 뒤)
    — '워단'의 '단', '진실로'의 '실로'처럼 다른 낱말의 끝소리로 걸리지 않게."""
    if is_short(word):
        return re.search(r'(?<![가-힣])' + re.escape(word), text) is not None
    return word.replace(' ', '') in text.replace(' ', '')


def build_places(folder):
    anc = load_ancient(folder)
    out, problems = [], []
    chapters = {}  # 'book:ch' → {곳 이름: 그 장에서 처음 나오는 절}
    for group, region in ((PLACES, False), (REGIONS, True)):
        for ko, fid, tier, find in group:
            o = anc.get(fid)
            if o is None:
                problems.append(f'{ko}: 자료에 {fid} 없음')
                continue
            pt = best_point(o)
            if pt is None:
                problems.append(f'{ko}: 좌표 없음')
                continue
            lon, lat, score, modern = pt
            if score < 400:
                problems.append(f'{ko}: 점수 {score} — 넣지 않음')
                continue
            if ko in AT:
                lon, lat = AT[ko]
            if not (W <= lon <= E and S <= lat <= N):
                problems.append(f'{ko}: 지도 밖 {lon},{lat}')
                continue
            osises = json.loads(o['extra']).get('osises') or []
            word = find or ko
            osises = [x for x in osises if x not in EXCLUDE.get(ko, ())]
            allow = ALLOW.get(ko, ())
            hits = [x for x in osises if name_in(word, verse_text(x)) or x in allow]
            if is_short(word):
                lost = [x for x in osises if x not in hits
                        and word in verse_text(x).replace(' ', '')]
                if lost:
                    print(f'  · {ko}: 다른 낱말에 붙은 절 {len(lost)} 뺌 — '
                          + ' / '.join(f'{x} {verse_text(x)[:24]}' for x in lost[:5]))
            if not hits:
                problems.append(f'{ko}: 본문에 "{word}" 없음 — {osises[:3]} '
                                f'{verse_text(osises[0])[:60] if osises else ""}')
                continue
            # 처음 나오는 절 + 고르게 셋 더
            pick = [hits[0]]
            for k in (1, 2, 3):
                x = hits[min(len(hits) - 1, k * len(hits) // 4)]
                if x not in pick:
                    pick.append(x)
            refs = []
            for x in pick:
                b, c, v = x.split('.')
                refs.append(f'{OSIS[b]}:{c}:{v}')
            types = o.get('types') or []
            kind = 'region' if region else next((KIND[t] for t in types if t in KIND), 'city')
            e = {'name': ko, 'en': re.sub(r' \d+$', '', fid), 'kind': kind, 'tier': tier,
                 'lon': round(lon, 4), 'lat': round(lat, 4), 'count': len(hits), 'refs': refs}
            if ko in NOTES:
                e['note'] = NOTES[ko]
            if score < 700:
                e['guess'] = True
            out.append(e)
            # 장마다 나오는 곳 — 자료가 그 절이라 하고, 본문에도 그 이름이 있는 절만
            for x in hits:
                b, c, v = x.split('.')
                seen = chapters.setdefault(f'{OSIS[b]}:{c}', {})
                seen[ko] = min(seen.get(ko, 999), int(v))
    by_chapter = {k: sorted(([n, v] for n, v in d.items()), key=lambda t: t[1])
                  for k, d in sorted(chapters.items())}
    return out, problems, by_chapter


# ── 땅 모양 ────────────────────────────────────────────────
def clip_ring(ring, closed=True):
    """네모(W,E,S,N)로 자르기 — Sutherland–Hodgman. 가장자리 따라 생기는 선은 화면 밖이라 괜찮다."""
    def clip(pts, inside, cut):
        res = []
        n = len(pts)
        for i in range(n):
            a, b = pts[i - 1], pts[i]
            if i == 0 and not closed:
                if inside(b):
                    res.append(b)
                continue
            ia, ib = inside(a), inside(b)
            if ia and ib:
                res.append(b)
            elif ia and not ib:
                res.append(cut(a, b))
            elif not ia and ib:
                res.append(cut(a, b))
                res.append(b)
        return res

    def cx(x):
        return lambda a, b: (x, a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]))

    def cy(y):
        return lambda a, b: (a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]), y)

    pts = [tuple(p[:2]) for p in ring]
    pad = 0.5
    for inside, cut in ((lambda p: p[0] >= W - pad, cx(W - pad)), (lambda p: p[0] <= E + pad, cx(E + pad)),
                        (lambda p: p[1] >= S - pad, cy(S - pad)), (lambda p: p[1] <= N + pad, cy(N + pad))):
        if not pts:
            break
        pts = clip(pts, inside, cut)
    return pts


def simplify(pts, tol):
    """Douglas–Peucker"""
    if len(pts) < 3:
        return pts
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        ax, ay = pts[a]
        bx, by = pts[b]
        dx, dy = bx - ax, by - ay
        d2 = dx * dx + dy * dy
        best, bi = 0.0, -1
        for i in range(a + 1, b):
            px, py = pts[i]
            if d2 == 0:
                d = math.hypot(px - ax, py - ay)
            else:
                t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / d2))
                d = math.hypot(px - (ax + t * dx), py - (ay + t * dy))
            if d > best:
                best, bi = d, i
        if best > tol and bi > 0:
            keep[bi] = True
            stack.append((a, bi))
            stack.append((bi, b))
    return [p for p, k in zip(pts, keep) if k]


def flat(pts):
    out = []
    for x, y in pts:
        out.append(round(x, 3))
        out.append(round(y, 3))
    return out


def polys(feature):
    g = feature['geometry']
    if g['type'] == 'Polygon':
        yield g['coordinates']
    elif g['type'] == 'MultiPolygon':
        yield from g['coordinates']


def lines(feature):
    g = feature['geometry']
    if g['type'] == 'LineString':
        yield g['coordinates']
    elif g['type'] == 'MultiLineString':
        yield from g['coordinates']


def build_land(folder):
    land, lakes, rivers = [], [], []
    for f in json.load(open(folder / 'ne_10m_land.geojson', encoding='utf-8'))['features']:
        for poly in polys(f):
            ring = clip_ring(poly[0])  # 바깥 테두리만 (안쪽 구멍 = 호수는 따로 그림)
            ring = simplify(ring, 0.005)
            if len(ring) >= 4:
                land.append(flat(ring))
    for f in json.load(open(folder / 'ne_10m_lakes.geojson', encoding='utf-8'))['features']:
        for poly in polys(f):
            xs = [p[0] for p in poly[0]]
            ys = [p[1] for p in poly[0]]
            if max(xs) < W or min(xs) > E or max(ys) < S or min(ys) > N:
                continue
            ring = simplify(clip_ring(poly[0]), 0.004)
            if len(ring) >= 4:
                lakes.append(flat(ring))
    want = ('Jordan', 'Nile', 'Euphrates', 'Tigris', 'Orontes', 'Litani')
    for f in json.load(open(folder / 'ne_10m_rivers_lake_centerlines.geojson', encoding='utf-8'))['features']:
        name = (f['properties'].get('name_en') or f['properties'].get('name') or '')
        if not any(w in name for w in want):
            continue
        for ln in lines(f):
            pts = simplify(clip_ring(ln, closed=False), 0.006)
            if len(pts) >= 2:
                rivers.append(flat(pts))
    return {'bounds': [W, E, S, N], 'land': land, 'lakes': lakes, 'rivers': rivers}


def main():
    folder = Path(sys.argv[1])
    places, problems, by_chapter = build_places(folder)
    for p in problems:
        print('  !', p)
    OUT_PLACES.write_text(json.dumps({
        'source': 'OpenBible.info Bible Geocoding Data · CC BY 4.0 · 이름은 개역한글 표기',
        'places': places,
    }, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    OUT_CHAPTERS.write_text(json.dumps({
        'source': 'OpenBible.info Bible Geocoding Data · CC BY 4.0',
        'chapters': by_chapter,
    }, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    print(f'곳이 나오는 장 {len(by_chapter)} · {OUT_CHAPTERS.stat().st_size // 1024}KB')
    land = build_land(folder)
    land['source'] = 'Natural Earth · 공개 도메인'
    OUT_LAND.write_text(json.dumps(land, separators=(',', ':')), encoding='utf-8')
    print(f'곳 {len(places)} (추정 {sum(1 for p in places if p.get("guess"))}) · '
          f'땅 {len(land["land"])} · 호수 {len(land["lakes"])} · 강 {len(land["rivers"])} · '
          f'{OUT_PLACES.stat().st_size // 1024}KB + {OUT_LAND.stat().st_size // 1024}KB')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
