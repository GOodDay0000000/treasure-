# -*- coding: utf-8 -*-
"""새로 쓴 어린이 성경 이야기(out_5.json 등)를 합치기 전에, 그리고 합친 뒤에 검사한다.

  python -I tools/kids_bible/check_new.py            (기본: tools/kids_bible/out_5.json)
  python -I tools/kids_bible/check_new.py 다른파일.json
  python -I tools/kids_bible/check_new.py --order    (합친 뒤의 차례표도 보여 줌)

검사하는 것 (이야기마다)
  - 꼭 있어야 할 칸이 비어 있지 않은지, 모양이 기존 48편과 같은지
  - id·order가 assets/data/kids_bible.json 과 겹치지 않는지, 새 파일 안에서도 겹치지 않는지
  - ref(읽을 범위)의 처음·끝 절이 개역한글(korv)에 있고 비어 있지 않은지, 처음이 끝보다 앞인지
  - verses(핵심 구절)·memory(외울 말씀)가 korv에 있고 빈 절(합쳐진 절)이 아닌지
  - verses에 text를 적어 두었으면 korv 본문과 한 글자도 다르지 않은지
  - after(어느 이야기 뒤에 놓을지)가 기존 id이거나 이 파일에서 먼저 나온 id인지
  - testament가 책(구약/신약)과 맞는지
  - 앱 테스트(test/kids_bible_test.dart)가 보는 규칙: 외울 말씀이 핵심 구절에 또 들어 있지 않은지,
    물음이 '?'로 끝나는지, 글에 겹친 빈칸·앞뒤 빈칸이 없는지, 구절 글이 5자를 넘는지
  - 새 이야기가 이미 assets/data/kids_bible.json 에 들어가 있으면(합친 뒤): 글이 이 파일과 같은지,
    after를 따른 자리에 있는지, order가 1부터 차례로 매겨졌는지
아무것도 고치지 않는다. 문제가 있으면 끝날 때 1을 돌려준다.
"""
import io
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
KORV = os.path.join(ROOT, 'assets', 'bible', 'korv')
EXISTING = os.path.join(ROOT, 'assets', 'data', 'kids_bible.json')
DEFAULT_NEW = os.path.join(ROOT, 'tools', 'kids_bible', 'out_5.json')

NT_BOOKS = {
    'matthew', 'mark', 'luke', 'john', 'acts', 'romans', '1corinthians', '2corinthians',
    'galatians', 'ephesians', 'philippians', 'colossians', '1thessalonians', '2thessalonians',
    '1timothy', '2timothy', 'titus', 'philemon', 'hebrews', 'james', '1peter', '2peter',
    '1john', '2john', '3john', 'jude', 'revelation',
}
REQUIRED = ['id', 'order', 'testament', 'title', 'emoji', 'ref', 'story', 'memory',
            'think', 'prayer', 'verses', 'after']
ALLOWED = set(REQUIRED)

_cache = {}


def chapter(book, ch):
    key = (book, ch)
    if key not in _cache:
        path = os.path.join(KORV, book, '%d.json' % ch)
        if not os.path.isfile(path):
            _cache[key] = None
        else:
            with io.open(path, encoding='utf-8') as f:
                _cache[key] = json.load(f)
    return _cache[key]


def verse_text(book, ch, vs):
    """그 절의 본문. 책·장·절이 없으면 None, 합쳐진 절이면 ''."""
    if not isinstance(book, str) or not isinstance(ch, int) or not isinstance(vs, int):
        return None
    verses = chapter(book, ch)
    if verses is None or vs < 1 or vs > len(verses):
        return None
    return verses[vs - 1]


def check(new_path, show_order=False):
    errors = []

    def err(sid, msg):
        errors.append('%s: %s' % (sid, msg))

    with io.open(EXISTING, encoding='utf-8') as f:
        existing = json.load(f)['stories']
    with io.open(new_path, encoding='utf-8') as f:
        new = json.load(f)
    if not isinstance(new, list) or not new:
        print('새 파일은 이야기 목록(list)이어야 해요')
        return 1

    # 이미 합친 뒤인가: 새 id가 모두 앱 파일에 들어 있으면 '합친 뒤'로 보고 견주어 본다
    all_existing = existing
    new_id_set = {s.get('id') for s in new if isinstance(s, dict)}
    merged = bool(new_id_set) and new_id_set <= {s['id'] for s in existing}
    if merged:
        existing = [s for s in existing if s['id'] not in new_id_set]

    old_ids = {s['id'] for s in existing}
    old_orders = {s['order'] for s in existing}
    old_titles = {s['title'] for s in existing}
    seen_ids, seen_orders = set(), set()

    def check_ref(sid, name, r, need_text=True):
        if not isinstance(r, dict):
            err(sid, '%s 모양이 틀림' % name)
            return None
        t = verse_text(r.get('book'), r.get('chapter'), r.get('verse'))
        label = '%s %s:%s' % (r.get('book'), r.get('chapter'), r.get('verse'))
        if t is None:
            err(sid, '%s %s — korv에 없는 절' % (name, label))
        elif need_text and not t.strip():
            err(sid, '%s %s — 빈 절(합쳐진 절)' % (name, label))
        elif need_text and (len(t.strip()) <= 5 or '절과 같음' in t):
            err(sid, '%s %s — 말씀으로 보여 줄 수 없는 글: %r' % (name, label, t))
        return t

    for i, s in enumerate(new):
        sid = s.get('id') or '#%d' % i
        for k in REQUIRED:
            v = s.get(k)
            if v is None or v == '' or v == [] or v == {}:
                err(sid, "'%s' 칸이 비었음" % k)
        for k in s:
            if k not in ALLOWED:
                err(sid, "모르는 칸 '%s'" % k)

        # id · order
        if sid in old_ids:
            err(sid, 'id가 기존 이야기와 겹침')
        if sid in seen_ids:
            err(sid, 'id가 새 파일 안에서 겹침')
        seen_ids.add(sid)
        o = s.get('order')
        if not isinstance(o, int) or isinstance(o, bool):
            err(sid, 'order는 정수여야 함')
        else:
            if o in old_orders and not merged:
                err(sid, 'order %d가 기존 이야기와 겹침' % o)
            if o in seen_orders:
                err(sid, 'order %d가 새 파일 안에서 겹침' % o)
            seen_orders.add(o)
        if s.get('title') in old_titles:
            err(sid, '제목이 기존 이야기와 같음')

        # after
        a = s.get('after')
        if a is not None and a not in old_ids and a not in (seen_ids - {sid}):
            err(sid, "after '%s' — 기존 id도, 앞에 나온 새 id도 아님" % a)

        # ref
        r = s.get('ref')
        if isinstance(r, dict):
            if set(r) != {'book', 'chapter', 'verse', 'chapterEnd', 'verseEnd'}:
                err(sid, 'ref 칸 이름이 틀림: %s' % sorted(r))
            else:
                check_ref(sid, 'ref 처음', r)
                check_ref(sid, 'ref 끝', {'book': r['book'], 'chapter': r['chapterEnd'],
                                         'verse': r['verseEnd']})
                if (r['chapter'], r['verse']) > (r['chapterEnd'], r['verseEnd']):
                    err(sid, 'ref 처음이 끝보다 뒤')
                t = s.get('testament')
                if t not in ('ot', 'nt'):
                    err(sid, "testament는 'ot' 또는 'nt'")
                elif (r['book'] in NT_BOOKS) != (t == 'nt'):
                    err(sid, 'testament가 책(%s)과 맞지 않음' % r['book'])
        else:
            err(sid, 'ref 모양이 틀림')

        # memory
        m = s.get('memory')
        if isinstance(m, dict) and set(m) != {'book', 'chapter', 'verse'}:
            err(sid, 'memory 칸 이름이 틀림: %s' % sorted(m))
        else:
            check_ref(sid, 'memory', m)

        # verses
        vs = s.get('verses')
        if not isinstance(vs, list) or not (2 <= len(vs) <= 3):
            err(sid, 'verses는 2~3절')
        else:
            seen_v = set()
            for v in vs:
                if not isinstance(v, dict) or not {'book', 'chapter', 'verse'} <= set(v) \
                        or not set(v) <= {'book', 'chapter', 'verse', 'text'}:
                    err(sid, 'verses 칸 모양이 틀림: %r' % (v,))
                    continue
                key = (v['book'], v['chapter'], v['verse'])
                if key in seen_v:
                    err(sid, 'verses에 같은 절이 두 번: %s %s:%s' % key)
                seen_v.add(key)
                if isinstance(m, dict) and key == (m.get('book'), m.get('chapter'), m.get('verse')):
                    err(sid, '외울 말씀과 핵심 구절이 같음: %s %s:%s' % key)
                t = check_ref(sid, 'verses', v)
                if 'text' in v and t is not None and v['text'] != t:
                    err(sid, 'verses %s %s:%s — 적어 둔 글이 korv 본문과 다름' % key)

        # story · think · prayer
        st = s.get('story')
        if not isinstance(st, list) or not all(isinstance(x, str) and x.strip() for x in st):
            err(sid, 'story는 빈 문단 없는 글 목록')
        elif not (8 <= len(st) <= 9):
            err(sid, 'story 문단 수 %d (기존은 8~9)' % len(st))
        th = s.get('think')
        if not isinstance(th, list) or len(th) != 2 or \
                not all(isinstance(x, str) and x.strip() for x in th):
            err(sid, 'think는 물음 2개')
        p = s.get('prayer')
        if not isinstance(p, str) or not p.strip().endswith('아멘.'):
            err(sid, "prayer는 '아멘.'으로 끝나는 글")
        for name in ('title', 'emoji'):
            if not isinstance(s.get(name), str) or not s.get(name, '').strip():
                err(sid, '%s가 글이 아님' % name)

        # 앱 테스트가 보는 글 규칙
        if isinstance(th, list):
            for q in th:
                if isinstance(q, str) and not q.endswith('?'):
                    err(sid, "물음이 '?'로 끝나지 않음: %s" % q)
        texts = [s.get('title'), p]
        texts += st if isinstance(st, list) else []
        texts += th if isinstance(th, list) else []
        for x in texts:
            if isinstance(x, str) and (x != x.strip() or '  ' in x):
                err(sid, '앞뒤 빈칸 또는 겹친 빈칸: %r' % x[:30])

    # after를 따라 끼워 넣은 차례. X 뒤에 A, A 뒤에 B, 다시 X 뒤에 C → X, A, B, C
    # (X에서 이어지는 사슬의 끝 뒤에 놓는다. 같은 after는 파일에 나온 순서대로)
    def merged_order():
        ids = [s['id'] for s in sorted(existing, key=lambda s: s['order'])]
        after = {s['id']: s.get('after') for s in new}

        def hangs_on(x, anchor):
            seen = set()
            while x in after and x not in seen:
                seen.add(x)
                x = after[x]
                if x == anchor:
                    return True
            return False

        for s in new:
            anchor = s.get('after')
            if anchor not in ids:
                return None
            at = ids.index(anchor) + 1
            while at < len(ids) and hangs_on(ids[at], anchor):
                at += 1
            ids.insert(at, s['id'])
        return ids

    if merged and not errors:
        app = {s['id']: s for s in all_existing}
        for s in new:
            a = app[s['id']]
            if 'after' in a:
                err(s['id'], "앱 파일에 'after' 칸이 남아 있음")
            for k in REQUIRED:
                if k in ('after', 'order'):
                    continue
                if a.get(k) != s.get(k):
                    err(s['id'], "앱 파일의 '%s'가 이 파일과 다름" % k)
        want = merged_order()
        got = [s['id'] for s in sorted(all_existing, key=lambda s: s['order'])]
        if want != got:
            err('차례', 'after를 따른 차례와 앱 파일의 차례가 다름')
        if [s['order'] for s in sorted(all_existing, key=lambda s: s['order'])] != \
                list(range(1, len(all_existing) + 1)):
            err('차례', 'order가 1부터 차례로 매겨지지 않음')

    if errors:
        print('문제 %d건' % len(errors))
        for e in errors:
            print('  -', e)
        return 1

    if merged:
        print('검사 통과: 새 이야기 %d편 — 이미 합쳐져 있고 앱 파일과 같음 (모두 %d편)'
              % (len(new), len(all_existing)))
    else:
        print('검사 통과: 새 이야기 %d편 (기존 %d편 → 합치면 %d편)'
              % (len(new), len(existing), len(existing) + len(new)))

    if show_order:
        ids = merged_order()
        titles = {s['id']: s['title'] for s in existing}
        for s in new:
            titles[s['id']] = s['title']
        new_ids = {s['id'] for s in new}
        print('합친 뒤 차례 (order를 1부터 다시 매김):')
        for n, sid in enumerate(ids, 1):
            print('  %2d %s %s — %s' % (n, '+' if sid in new_ids else ' ', sid, titles[sid]))
    return 0


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    sys.exit(check(args[0] if args else DEFAULT_NEW, '--order' in sys.argv))
