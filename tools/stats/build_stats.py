"""성경 통계를 앱에 든 개역한글 본문에서 직접 센다 → assets/data/bible_stats.json
- 절: 빈 절(앞뒤 절에 합쳐진 절)은 세지 않는다.
- 낱말: '그 낱말이 들어 있는 절의 수'. 어절이 그 낱말로 시작할 때만 센다(예: '먹기도'의 '기도'는 빼고 '기도하여'는 넣음).
- 듣는 시간: AI 낭독(M5) 녹음 길이의 합 (D:/bible_new/audio_out).
- 연결: cross_references.json (OpenBible.info, CC BY 4.0) 에서 다른 절이 그 절을 가리키는 횟수.
"""
import json, re, pathlib, collections, sys
R = pathlib.Path(__file__).resolve().parents[2]
B = R / "assets/bible/korv"
AUDIO = pathlib.Path("D:/bible_new/audio_out/M5")
src = (R / "lib/pages/book_select_page.dart").read_text(encoding="utf-8")
books = [(k, n, int(c)) for k, n, c in re.findall(r"\{'key':'(\w+)',\s*'name':'([^']+)',\s*'abbr':'[^']+',\s*'chapters':(\d+)\}", src)][:66]
assert len(books) == 66, len(books)
NT = 39
verses = []  # (book index, ch, v, text)
chap = []
for bi, (k, n, c) in enumerate(books):
    for ch in range(1, c + 1):
        t = json.loads((B / k / f"{ch}.json").read_text(encoding="utf-8"))
        vs = [(bi, ch, i + 1, x.strip()) for i, x in enumerate(t) if x.strip() and x.strip() != "(없음)"]
        verses += vs
        chap.append((bi, ch, len(vs), sum(len(re.sub(r"[^가-힣]", "", x[3])) for x in vs)))
syl = lambda s: len(re.sub(r"[^가-힣]", "", s))
ref = lambda b, c, v=1: f"{books[b][0]}:{c}:{v}"
sec = [0.0] * 66
for bi, (k, n, c) in enumerate(books):
    for ch in range(1, c + 1):
        sec[bi] += json.loads((AUDIO / k / f"{ch}.json").read_text(encoding="utf-8"))["d"]
out = {"books": [{"k": k, "c": c, "v": sum(1 for x in verses if x[0] == bi),
                  "s": sum(x[3] for x in chap if x[0] == bi), "m": round(sec[bi] / 60)} for bi, (k, n, c) in enumerate(books)]}
out["total"] = {"chapters": len(chap), "verses": len(verses), "syllables": sum(x[3] for x in chap), "minutes": round(sum(sec) / 60)}
L = lambda rows: [{"ref": r, "n": n} for r, n in rows]
by = sorted(chap, key=lambda x: -x[3]); out["longChapters"] = L([(ref(x[0], x[1]), x[2]) for x in sorted(chap, key=lambda x: (-x[2], -x[3]))[:5]])
out["shortChapters"] = L([(ref(x[0], x[1]), x[2]) for x in sorted(chap, key=lambda x: (x[2], x[3]))[:5]])
# 뒤 절이 합쳐져 있는 절은 길이를 견줄 수 없어 뺀다
nxt_empty = {(bi, ch, i) for bi, (k, n, c) in enumerate(books) for ch in range(1, c + 1)
             for i, x in enumerate(json.loads((B / k / f"{ch}.json").read_text(encoding="utf-8"))) if not x.strip()}
vs = sorted([x for x in verses if x[:3] not in nxt_empty], key=lambda x: -syl(x[3]))
out["longVerses"] = L([(ref(*x[:3]), syl(x[3])) for x in vs[:5]])
out["shortVerses"] = L([(ref(*x[:3]), syl(x[3])) for x in vs[::-1][:5]])
WORDS = json.loads((pathlib.Path(__file__).parent / "words.json").read_text(encoding="utf-8"))
def count(pats):
    rx = re.compile(r"(?<![가-힣])(?:" + "|".join(pats) + ")")
    r = [0] * 66
    for x in verses:
        if rx.search(x[3]): r[x[0]] += 1
    return r
out["words"] = [{"w": w["w"], "q": w["p"], "n": count(w["p"]), **({"note": w["note"]} if "note" in w else {})} for w in WORDS]
cr = json.loads((R / "assets/data/cross_references.json").read_text(encoding="utf-8"))
inc = collections.Counter(); ki = {k: i for i, (k, _, _) in enumerate(books)}
otnt = [[0, 0], [0, 0]]
for a, l in cr.items():
    for b in l:
        m = re.match(r"(\w+):(\d+):(\d+)", b)
        inc[m.group(0)] += 1
        otnt[ki[a.split(":")[0]] >= NT][ki[m.group(1)] >= NT] += 1
out["linked"] = L(inc.most_common(10)); out["links"] = {"total": sum(map(sum, otnt)), "grid": otnt}
mid = chap[len(chap) // 2]; out["middle"] = ref(mid[0], mid[1])
(R / "assets/data/bible_stats.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
if __name__ == "__main__":
    T = {f"{books[x[0]][0]}:{x[1]}:{x[2]}": x[3] for x in verses}
    print(out["total"], "OT", sum(b["v"] for b in out["books"][:39]), sum(b["m"] for b in out["books"][:39]))
    for k in ("longChapters", "shortChapters"): print(k, out[k])
    for k in ("longVerses", "shortVerses", "linked"):
        for x in out[k]: print(k, x, T.get(x["ref"], "?")[:60])
    print(out["links"], out["middle"])
    for w in out["words"]: print(w["w"], sum(w["n"]), "OT", sum(w["n"][:39]), [(books[i][1], w["n"][i]) for i in sorted(range(66), key=lambda i: -w["n"][i])[:3]])
