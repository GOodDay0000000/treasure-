"""주제 원고(topics_src.py) → assets/data/topics.json. 구절이 있는지, 인용이 본문과 맞는지, 원어 번호가 맞는지 검사한다."""
import json, re, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from topics_src import T
R = pathlib.Path(__file__).resolve().parents[2]
src = (R / "lib/pages/book_select_page.dart").read_text(encoding="utf-8")
AB = {a: k for k, a in re.findall(r"\{'key':'(\w+)',\s*'name':'[^']+',\s*'abbr':'([^']+)'", src)}
L = lambda p: json.loads((R / p).read_text(encoding="utf-8"))
D = {"H": {x["id"]: x for x in L("assets/data/hebrew_dict.json")}, "G": {}}
for x in L("assets/data/greek_dict.json"):  # 같은 번호가 둘이면(32a·32b) 헬라어 글자가 있는 쪽
    if x["id"] not in D["G"] or x.get("greek"): D["G"][x["id"]] = x
stats = {w["w"] for w in L("assets/data/bible_stats.json")["words"]}
cache, err = {}, []
def text(k, c):
    if (k, c) not in cache:
        p = R / f"assets/bible/korv/{k}/{c}.json"
        cache[k, c] = json.loads(p.read_text(encoding="utf-8")) if p.exists() else []
    return cache[k, c]
def ref(a, cv, where):
    c, v = map(int, cv.split(":")); k = AB[a]; t = text(k, c)
    if v > len(t) or not t[v - 1].strip() or t[v - 1].strip() == "(없음)": err.append(f"{where}: 없는 구절 {a} {cv}")
    return f"{k}:{c}:{v}"
def refs(s, where):
    x = s.split(); return [ref(x[i], x[i + 1], where) for i in range(0, len(x), 2)]
ids = {t["id"] for t in T}
alltext = None
out = {}
for t in T:
    w = t["title"]
    words = []
    for n, lemma, kr, desc in t["words"]:
        e = D[n[0]].get(int(n[1:]))
        if not e and not lemma: err.append(f"{w}: 원어 없음 {n}")
        if not (lemma or (e or {}).get("hebrew") or (e or {}).get("greek")): err.append(f"{w}: 원어 글자 없음 {n}")
        words.append({"n": n, "lemma": lemma or (e or {}).get("hebrew") or (e or {}).get("greek"), "kr": kr, "desc": desc, "inDict": bool(e)})
    g = [{"t": a, "refs": refs(b, w)} for a, b in t["groups"]]
    f = [{"t": a, "text": b, "refs": refs(c, w)} for a, b, c in t["flow"]]
    rd = t["read"].split(); read = [f"{AB[rd[i]]}:{rd[i+1]}" for i in range(0, len(rd), 2)]
    for r in read:
        k, c = r.split(":")
        if not text(k, int(c)): err.append(f"{w}: 없는 장 {r}")
    rel = t["related"].split()
    if set(rel) - ids: err.append(f"{w}: 관련 주제 {rel}")
    stat = t["stat"] if t["stat"] in stats else None
    if t["stat"] and not stat: print("통계 낱말 없음:", w, t["stat"])
    blob = json.dumps(t, ensure_ascii=False)
    for a, cv in re.findall(r"(?<![가-힣])(" + "|".join(sorted(AB, key=len, reverse=True)) + r") (\d+:\d+)", blob): ref(a, cv, w + " 글")
    for q in re.findall(r"“([^”]+)”", blob):
        if alltext is None:
            alltext = "".join("".join(json.loads(p.read_text(encoding="utf-8"))) for p in (R / "assets/bible/korv").glob("*/*.json")).replace(" ", "")
        if q.replace(" ", "") not in alltext: err.append(f"{w}: 본문과 다른 인용 {q}")
    out[t["id"]] = {"id": t["id"], "title": w, "define": t["define"], "intro": t["intro"], "words": words, "flow": f,
                    "groups": g, "views": t["views"], "read": read, "related": rel, "stat": stat}
if err: print("\n".join(err)); sys.exit(1)
(R / "assets/data/topics.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
print(len(out), "주제,", sum(len({r for g in t["groups"] + t["flow"] for r in g["refs"]}) for t in out.values()), "구절")
