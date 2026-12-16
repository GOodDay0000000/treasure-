"""홈 시안 HTML에 쓰인 글자만 글꼴에서 뽑아 넣어 한 파일로 만든다."""
import base64, io, pathlib
from fontTools import subset
H = pathlib.Path(__file__).parent
F = H.parent / "assets/fonts"
src = (H / "home_src.html").read_text(encoding="utf-8")
def face(fam, w, f):
    o = subset.Options(); o.flavor = "woff2"
    font = subset.load_font(str(F / f), o)
    s = subset.Subsetter(o); s.populate(text=src); s.subset(font)
    b = io.BytesIO(); subset.save_font(font, b, o)
    return f"@font-face{{font-family:{fam};font-weight:{w};src:url(data:font/woff2;base64,{base64.b64encode(b.getvalue()).decode()})}}"
css = "\n".join([face("M", 400, "NanumMyeongjo-Regular.ttf"), face("M", 700, "NanumMyeongjo-Bold.ttf"), face("D", 700, "DancingScript-Bold.ttf")])
(H / "home_drafts.html").write_text(src.replace("/*FONTS*/", css), encoding="utf-8")
