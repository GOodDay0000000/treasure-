"""Supertonic 3 (Supertone, 모델 OpenRAIL-M · 코드 MIT)로 한 장을 목소리별로 읽혀 샘플을 만든다.
이 컴퓨터에서만 돌고 키·비용 없음. 처음 실행 때 모델을 Hugging Face에서 받는다.

실행:
    D:\\bible_new\\tts_env2\\Scripts\\python.exe tools\\tts_sample\\supertonic_sample.py [book] [chapter] [voices] [speed] [steps]
    예) ... genesis 1 M1,M2,M3,M4,M5,F1,F2 0.95 16
결과: tools/tts_sample/out/supertonic-<voice>.wav
"""
import json
import pathlib
import sys
import time

import numpy as np
import soundfile as sf
from supertonic import TTS

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = pathlib.Path(__file__).resolve().parent / "out"
NAMES = {"genesis": "창세기", "psalms": "시편", "john": "요한복음", "matthew": "마태복음", "isaiah": "이사야"}


def main():
    book = sys.argv[1] if len(sys.argv) > 1 else "genesis"
    chapter = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    voices = (sys.argv[3] if len(sys.argv) > 3 else "M1,M2,M3,M4,M5,F1,F2").split(",")
    speed = float(sys.argv[4]) if len(sys.argv) > 4 else 0.95
    steps = int(sys.argv[5]) if len(sys.argv) > 5 else 16

    verses = json.loads((ROOT / "assets" / "bible" / "korv" / book / f"{chapter}.json").read_text(encoding="utf-8"))
    verses = [v.strip() for v in verses if v.strip()]
    unit = "편" if book == "psalms" else "장"
    lines = [f"{NAMES.get(book, book)} {chapter}{unit}."] + [v + "." for v in verses]

    tts = TTS(model="supertonic-3")
    sr = tts.sample_rate
    gap = np.zeros(int(sr * 0.5), dtype=np.float32)  # 절 사이 쉼
    OUT.mkdir(exist_ok=True)

    for name in voices:
        style = tts.get_voice_style(name)
        t0 = time.time()
        parts = []
        for line in lines:
            wav, _ = tts.synthesize(line, voice_style=style, lang="ko", speed=speed, total_steps=steps)
            parts += [np.asarray(wav, dtype=np.float32).squeeze(), gap]
        audio = np.concatenate(parts)
        path = OUT / f"supertonic-{name}.wav"
        sf.write(path, audio, sr)
        print(f"saved {path.name} {len(audio) / sr:.0f}s in {time.time() - t0:.0f}s", flush=True)


if __name__ == "__main__":
    main()
