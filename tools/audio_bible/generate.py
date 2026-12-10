"""음성 성경 만들기 — Supertonic 3(Supertone, 모델 OpenRAIL-M · 코드 MIT)로 개역한글 본문을 장마다 mp3로 만든다.

장마다 두 파일:
    <out>/<voice>/<book>/<chapter>.mp3   — '창세기 1장.' + 1절 … 끝 절 (절 사이 0.5초 쉼)
    <out>/<voice>/<book>/<chapter>.json  — {"v":[[절, 시작초, 끝초], ...], "d": 전체초}
                                           앱이 읽는 절 하이라이트·절로 건너뛰기에 씀. 빈 절(합쳐진 절)은 빠짐
이미 있는 장은 건너뛰므로 끊겼다가 다시 돌려도 이어서 만든다.

실행:
    D:\\bible_new\\tts_env2\\Scripts\\python.exe tools\\audio_bible\\generate.py --voices M5,F1 --books genesis
    --books all 이면 66권 전체. --out 기본값 D:\\bible_new\\audio_out (저장소 밖, 커서 git에 안 넣음)
"""
import argparse
import json
import pathlib
import sys
import time

import numpy as np
import soundfile as sf
from supertonic import TTS

ROOT = pathlib.Path(__file__).resolve().parents[2]
KORV = ROOT / "assets" / "bible" / "korv"

# 권 순서와 한글 이름 (lib/pages/book_select_page.dart 와 같은 순서)
BOOKS = [
    ("genesis", "창세기"), ("exodus", "출애굽기"), ("leviticus", "레위기"), ("numbers", "민수기"),
    ("deuteronomy", "신명기"), ("joshua", "여호수아"), ("judges", "사사기"), ("ruth", "룻기"),
    ("1samuel", "사무엘상"), ("2samuel", "사무엘하"), ("1kings", "열왕기상"), ("2kings", "열왕기하"),
    ("1chronicles", "역대상"), ("2chronicles", "역대하"), ("ezra", "에스라"), ("nehemiah", "느헤미야"),
    ("esther", "에스더"), ("job", "욥기"), ("psalms", "시편"), ("proverbs", "잠언"),
    ("ecclesiastes", "전도서"), ("songofsolomon", "아가"), ("isaiah", "이사야"), ("jeremiah", "예레미야"),
    ("lamentations", "예레미야애가"), ("ezekiel", "에스겔"), ("daniel", "다니엘"), ("hosea", "호세아"),
    ("joel", "요엘"), ("amos", "아모스"), ("obadiah", "오바댜"), ("jonah", "요나"), ("micah", "미가"),
    ("nahum", "나훔"), ("habakkuk", "하박국"), ("zephaniah", "스바냐"), ("haggai", "학개"),
    ("zechariah", "스가랴"), ("malachi", "말라기"),
    ("matthew", "마태복음"), ("mark", "마가복음"), ("luke", "누가복음"), ("john", "요한복음"),
    ("acts", "사도행전"), ("romans", "로마서"), ("1corinthians", "고린도전서"), ("2corinthians", "고린도후서"),
    ("galatians", "갈라디아서"), ("ephesians", "에베소서"), ("philippians", "빌립보서"), ("colossians", "골로새서"),
    ("1thessalonians", "데살로니가전서"), ("2thessalonians", "데살로니가후서"), ("1timothy", "디모데전서"),
    ("2timothy", "디모데후서"), ("titus", "디도서"), ("philemon", "빌레몬서"), ("hebrews", "히브리서"),
    ("james", "야고보서"), ("1peter", "베드로전서"), ("2peter", "베드로후서"), ("1john", "요한일서"),
    ("2john", "요한이서"), ("3john", "요한삼서"), ("jude", "유다서"), ("revelation", "요한계시록"),
]
NAME = dict(BOOKS)

GAP = 0.5      # 절 사이 쉼(초)
LEAD = 0.25    # 장 첫머리 여백
SPEED = 0.95
STEPS = 16


def clean(v: str) -> str:
    # 대괄호(사본 차이 표시)는 읽지 않음
    return v.replace("[", "").replace("]", "").strip()


def make_chapter(tts, style, book, ch, out_dir: pathlib.Path):
    mp3 = out_dir / f"{ch}.mp3"
    meta = out_dir / f"{ch}.json"
    if mp3.exists() and meta.exists():
        return False
    verses = json.loads((KORV / book / f"{ch}.json").read_text(encoding="utf-8"))
    sr = tts.sample_rate
    gap = np.zeros(int(sr * GAP), dtype=np.float32)
    parts = [np.zeros(int(sr * LEAD), dtype=np.float32)]
    t = LEAD
    unit = "편" if book == "psalms" else "장"
    head, _ = tts.synthesize(f"{NAME[book]} {ch}{unit}.", voice_style=style, lang="ko", speed=SPEED, total_steps=STEPS)
    head = np.asarray(head, dtype=np.float32).squeeze()
    parts += [head, gap]
    t += len(head) / sr + GAP
    marks = []
    for i, raw in enumerate(verses, start=1):
        text = clean(str(raw))
        if not text:
            continue
        wav, _ = tts.synthesize(text + ".", voice_style=style, lang="ko", speed=SPEED, total_steps=STEPS)
        wav = np.asarray(wav, dtype=np.float32).squeeze()
        start = t
        parts += [wav, gap]
        t += len(wav) / sr + GAP
        marks.append([i, round(start, 2), round(start + len(wav) / sr, 2)])
    audio = np.concatenate(parts)
    out_dir.mkdir(parents=True, exist_ok=True)
    tmp = out_dir / f"{ch}.tmp.mp3"
    sf.write(tmp, audio, sr, format="MP3", subtype="MPEG_LAYER_III", compression_level=0.6)
    tmp.replace(mp3)
    meta.write_text(json.dumps({"v": marks, "d": round(len(audio) / sr, 2)}, separators=(",", ":")), encoding="utf-8")
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--voices", default="M5,F1")
    ap.add_argument("--books", default="genesis", help="쉼표로 여러 권, 또는 all")
    ap.add_argument("--chapters", default="", help="예: 1-3 (한 권일 때만)")
    ap.add_argument("--out", default=r"D:\bible_new\audio_out")
    a = ap.parse_args()

    books = [b for b, _ in BOOKS] if a.books == "all" else a.books.split(",")
    out = pathlib.Path(a.out)
    tts = TTS(model="supertonic-3")
    styles = {v: tts.get_voice_style(v) for v in a.voices.split(",")}

    for book in books:
        n = len(list((KORV / book).glob("*.json")))
        chs = range(1, n + 1)
        if a.chapters:
            lo, _, hi = a.chapters.partition("-")
            chs = range(int(lo), int(hi or lo) + 1)
        for ch in chs:
            for voice, style in styles.items():
                t0 = time.time()
                made = make_chapter(tts, style, book, ch, out / voice / book)
                if made:
                    print(f"{voice} {book} {ch} {time.time() - t0:.0f}s", flush=True)
    print("done", flush=True)


if __name__ == "__main__":
    sys.exit(main())
