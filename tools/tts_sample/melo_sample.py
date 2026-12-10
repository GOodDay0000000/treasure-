"""MeloTTS(MIT, 오픈소스)로 한 장을 읽혀 mp3/wav 샘플을 만든다. 이 컴퓨터에서만 돌고 키·비용 없음.

실행 (MeloTTS를 설치한 파이썬으로):
    D:\\bible_new\\tts_env\\Scripts\\python.exe tools\\tts_sample\\melo_sample.py [book] [chapter] [speed]
결과: tools/tts_sample/out/melo-KR-<speed>.wav
"""
import json
import pathlib
import sys

import numpy as np
import soundfile as sf
from melo.api import TTS

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = pathlib.Path(__file__).resolve().parent / "out"
NAMES = {"genesis": "창세기", "psalms": "시편", "john": "요한복음", "matthew": "마태복음", "isaiah": "이사야"}


def main():
    book = sys.argv[1] if len(sys.argv) > 1 else "genesis"
    chapter = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    speed = float(sys.argv[3]) if len(sys.argv) > 3 else 0.95
    verses = json.loads((ROOT / "assets" / "bible" / "korv" / book / f"{chapter}.json").read_text(encoding="utf-8"))
    verses = [v.strip() for v in verses if v.strip()]
    unit = "편" if book == "psalms" else "장"
    lines = [f"{NAMES.get(book, book)} {chapter}{unit}."] + [v + "." for v in verses]

    model = TTS(language="KR", device="auto")
    speaker = model.hps.data.spk2id["KR"]
    sr = model.hps.data.sampling_rate
    gap = np.zeros(int(sr * 0.45), dtype=np.float32)  # 절 사이 쉼

    parts = []
    for i, line in enumerate(lines):
        audio = model.tts_to_file(line, speaker, None, speed=speed, quiet=True)
        parts += [np.asarray(audio, dtype=np.float32), gap]
        print(f"{i}/{len(lines) - 1}", flush=True)

    OUT.mkdir(exist_ok=True)
    path = OUT / f"melo-KR-{speed}.wav"
    sf.write(path, np.concatenate(parts), sr)
    print("saved", path)


if __name__ == "__main__":
    main()
