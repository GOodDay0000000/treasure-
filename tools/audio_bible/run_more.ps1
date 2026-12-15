# 다른 번역본 AI 낭독(M5·F1) 만들기 — 개역개정 먼저, 그다음 영어 KJV. 끊겨도 다시 실행하면 이어서 만든다.
# 개역개정은 저작권이 있어 이 컴퓨터에만 둔다 (본문 D:\bible_new\audio_src\krv, 음성 D:\bible_new\audio_out\krv). 허락 전에는 앱·사이트에 넣지 않는다.
# 기록: D:\bible_new\audio_out\generate_more.log
$Host.UI.RawUI.WindowTitle = 'Treasure - AI audio Bible (krv, kjv)'
Set-Location (Resolve-Path (Join-Path $PSScriptRoot '..\..'))
$env:PYTHONIOENCODING = 'utf-8'
$env:PYTHONUTF8 = '1'
Get-ChildItem 'D:\bible_new\audio_out' -Recurse -Filter '*.tmp.mp3' -ErrorAction SilentlyContinue | Remove-Item -Force
$py = 'D:\bible_new\tts_env2\Scripts\python.exe'
$log = 'D:\bible_new\audio_out\generate_more.log'
& $py -u 'tools\audio_bible\generate.py' --version krv --src 'D:\bible_new\audio_src\krv' --voices M5,F1 --books all 2>$null | Tee-Object -FilePath $log -Append
& $py -u 'tools\audio_bible\generate.py' --version kjv --voices M5,F1 --books all 2>$null | Tee-Object -FilePath $log -Append
Write-Host ''
Write-Host '끝났어요. 이 창은 닫아도 돼요.'
