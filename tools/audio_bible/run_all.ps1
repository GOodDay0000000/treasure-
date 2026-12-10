# 성경 전체 AI 낭독(M5·F1) 만들기 — 따로 떠 있는 창에서 돌린다. 끊겨도 다시 실행하면 이어서 만든다.
# 기록: D:\bible_new\audio_out\generate.log
$Host.UI.RawUI.WindowTitle = 'Treasure - AI audio Bible (M5, F1)'
Set-Location (Resolve-Path (Join-Path $PSScriptRoot '..\..'))
$env:PYTHONIOENCODING = 'utf-8'
$env:PYTHONUTF8 = '1'
New-Item -ItemType Directory -Force 'D:\bible_new\audio_out' | Out-Null
Get-ChildItem 'D:\bible_new\audio_out' -Recurse -Filter '*.tmp.mp3' -ErrorAction SilentlyContinue | Remove-Item -Force
& 'D:\bible_new\tts_env2\Scripts\python.exe' -u 'tools\audio_bible\generate.py' --voices M5,F1 --books all 2>$null |
  Tee-Object -FilePath 'D:\bible_new\audio_out\generate.log' -Append
Write-Host ''
Write-Host '끝났어요. 이 창은 닫아도 돼요.'
