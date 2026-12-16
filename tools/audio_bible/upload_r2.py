"""AI 낭독 파일을 Cloudflare R2에 올린다. 끊겨도 다시 실행하면 안 올라간 것만 이어서 올린다.

올라가는 자리:  <번역본>/<목소리>/<책>/<장>.mp3 , .json   (예: korv/M5/genesis/1.mp3)
앱 빌드:        --dart-define=AUDIO_BASE_URL=https://<내 도메인>/korv

공개해도 되는 번역본(PUBLIC)만 올린다. 개역개정(krv)은 저작권이 있어 허락 전에는 올리지 않는다.

실행 (키는 실행할 때 창에서 묻는다. 파일에 저장하지 않고, 화면에도 보이지 않는다):
    D:\\bible_new\\upload_env\\Scripts\\python.exe tools\\audio_bible\\upload_r2.py --dry-run
    D:\\bible_new\\upload_env\\Scripts\\python.exe tools\\audio_bible\\upload_r2.py --bucket <버킷 이름>
"""
import argparse
import getpass
import os
import pathlib
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed

PUBLIC = {"korv", "kjv"}
TYPES = {".mp3": "audio/mpeg", ".json": "application/json"}
CACHE = "public, max-age=86400"


def collect(out: pathlib.Path, version: str, voices):
    """(올릴 이름, 파일) 목록. mp3와 json이 둘 다 있는 장만."""
    root = out if version == "korv" else out / version
    items = []
    for voice in voices:
        for mp3 in sorted((root / voice).glob("*/*.mp3")):
            meta = mp3.with_suffix(".json")
            if mp3.name.endswith(".tmp.mp3") or not meta.exists():
                continue
            for f in (mp3, meta):
                items.append((f"{version}/{voice}/{f.parent.name}/{f.name}", f))
    return items


def existing(s3, bucket, prefix):
    sizes = {}
    for page in s3.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=prefix):
        for o in page.get("Contents", []):
            sizes[o["Key"]] = o["Size"]
    return sizes


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", default="korv")
    ap.add_argument("--voices", default="M5,F1")
    ap.add_argument("--out", default=r"D:\bible_new\audio_out")
    ap.add_argument("--bucket", default="")
    ap.add_argument("--endpoint", default="", help="비우면 계정 ID를 물어 R2 주소를 만든다")
    ap.add_argument("--dry-run", action="store_true", help="올리지 않고 개수와 크기만")
    a = ap.parse_args()

    if a.version not in PUBLIC:
        print(f"'{a.version}'은(는) 공개할 수 있는 번역본이 아니라서 올리지 않아요. (가능: {', '.join(sorted(PUBLIC))})")
        return 2
    items = collect(pathlib.Path(a.out), a.version, a.voices.split(","))
    total = sum(f.stat().st_size for _, f in items)
    print(f"{a.version}: 파일 {len(items)}개, {total / 2**30:.2f} GB")
    if a.dry_run or not items:
        return 0
    if not a.bucket:
        print("--bucket 으로 버킷 이름을 알려 주세요.")
        return 2

    import boto3
    from botocore.config import Config

    endpoint = a.endpoint or f"https://{input('Cloudflare 계정 ID: ').strip()}.r2.cloudflarestorage.com"
    key = os.environ.get("R2_ACCESS_KEY_ID") or getpass.getpass("Access Key ID (안 보임): ").strip()
    secret = os.environ.get("R2_SECRET_ACCESS_KEY") or getpass.getpass("Secret Access Key (안 보임): ").strip()
    s3 = boto3.client("s3", endpoint_url=endpoint, aws_access_key_id=key, aws_secret_access_key=secret,
                      region_name="auto", config=Config(max_pool_connections=8, retries={"max_attempts": 5}))

    done = existing(s3, a.bucket, f"{a.version}/")
    todo = [(k, f) for k, f in items if done.get(k) != f.stat().st_size]
    print(f"이미 올라간 것 {len(items) - len(todo)}개, 올릴 것 {len(todo)}개")

    def put(k, f):
        s3.put_object(Bucket=a.bucket, Key=k, Body=f.read_bytes(),
                      ContentType=TYPES[f.suffix], CacheControl=CACHE)

    failed = []
    with ThreadPoolExecutor(6) as pool:
        jobs = {pool.submit(put, k, f): k for k, f in todo}
        for n, job in enumerate(as_completed(jobs), start=1):
            if job.exception():
                failed.append(jobs[job])
                print("실패:", jobs[job], job.exception(), flush=True)
            if n % 100 == 0 or n == len(todo):
                print(f"{n}/{len(todo)}", flush=True)

    done = existing(s3, a.bucket, f"{a.version}/")
    missing = [k for k, f in items if done.get(k) != f.stat().st_size]
    if failed or missing:
        print(f"아직 안 올라간 것 {len(missing)}개. 다시 실행하면 이어서 올려요.")
        return 1
    print("다 올라갔어요.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
