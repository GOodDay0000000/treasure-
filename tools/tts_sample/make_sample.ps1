# tools/tts_sample/make_sample.ps1
#
# 한 장(기본: 창세기 1장)을 여러 AI 음성 서비스로 읽혀 mp3 샘플을 만든다. 들어 보고 목소리를 고르기 위한 것.
# 키는 환경 변수에서만 읽는다 (파일·저장소에 키를 적지 않음). 키가 있는 서비스만 만든다.
#
#   마이크로소프트 Azure   $env:AZURE_SPEECH_KEY, $env:AZURE_SPEECH_REGION (예: koreacentral)
#   구글 Cloud TTS         $env:GOOGLE_TTS_KEY
#   네이버 클로바 보이스    $env:NCP_CLOVA_ID, $env:NCP_CLOVA_SECRET
#   일레븐랩스             $env:ELEVENLABS_KEY
#
# 실행: powershell -ExecutionPolicy Bypass -File tools\tts_sample\make_sample.ps1 [-Book genesis] [-Chapter 1] [-DryRun]
# 결과: tools\tts_sample\out\<서비스>-<목소리>.mp3  (out 폴더는 git에 안 올라감)

param(
  [string]$Book = 'genesis',
  [int]$Chapter = 1,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$out = Join-Path $PSScriptRoot 'out'
New-Item -ItemType Directory -Force $out | Out-Null

$verses = [IO.File]::ReadAllText((Join-Path $root "assets\bible\korv\$Book\$Chapter.json"), [Text.Encoding]::UTF8) | ConvertFrom-Json
$verses = @($verses | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
$names = @{ genesis = '창세기'; psalms = '시편'; john = '요한복음'; matthew = '마태복음'; isaiah = '이사야' }
$heading = if ($names[$Book]) { "$($names[$Book]) $Chapter" + '장' } else { "$Book $Chapter" }
$unit = if ($Book -eq 'psalms') { '편' } else { '장' }
$heading = $heading -replace '장$', $unit

function Esc([string]$s) { [Security.SecurityElement]::Escape($s) }
function Utf8Len([string]$s) { [Text.Encoding]::UTF8.GetByteCount($s) }

# 절들을 [maxBytes] 안에 들어가게 묶음 (서비스마다 한 번에 보낼 수 있는 길이가 다름)
function Split-Chunks([string[]]$items, [int]$maxBytes, [scriptblock]$measure) {
  $chunks = New-Object Collections.Generic.List[object]
  $cur = New-Object Collections.Generic.List[string]
  foreach ($it in $items) {
    $trial = @($cur) + $it
    if ($cur.Count -gt 0 -and (& $measure $trial) -gt $maxBytes) {
      $chunks.Add(@($cur)); $cur = New-Object Collections.Generic.List[string]
    }
    $cur.Add($it)
  }
  if ($cur.Count) { $chunks.Add(@($cur)) }
  return ,$chunks
}

$lines = @("$heading.") + @($verses | ForEach-Object { "$_." })
$totalChars = ($lines -join ' ').Length
Write-Host "$heading : $($verses.Count)절, 약 $totalChars 자"

function Save-Mp3([string]$file, [byte[][]]$parts) {
  $fs = [IO.File]::Create($file)
  try { foreach ($p in $parts) { $fs.Write($p, 0, $p.Length) } } finally { $fs.Close() }
  Write-Host "  저장: $file ($([Math]::Round((Get-Item $file).Length / 1KB)) KB)"
}

function Post-Bytes([string]$url, [hashtable]$headers, [byte[]]$body, [string]$contentType) {
  $req = [Net.HttpWebRequest]::Create($url)
  $req.Method = 'POST'; $req.ContentType = $contentType
  foreach ($k in $headers.Keys) {
    if ($k -eq 'User-Agent') { $req.UserAgent = $headers[$k] } else { $req.Headers.Add($k, $headers[$k]) }
  }
  $s = $req.GetRequestStream(); $s.Write($body, 0, $body.Length); $s.Close()
  try { $resp = $req.GetResponse() } catch [Net.WebException] {
    $r = $_.Exception.Response
    $msg = if ($r) { (New-Object IO.StreamReader($r.GetResponseStream())).ReadToEnd() } else { $_.Exception.Message }
    throw "HTTP 오류: $msg"
  }
  $ms = New-Object IO.MemoryStream; $resp.GetResponseStream().CopyTo($ms); $resp.Close()
  return ,$ms.ToArray()
}

$made = 0

# ── 마이크로소프트 Azure (뉴럴) ─────────────────────────────
if ($env:AZURE_SPEECH_KEY -and $env:AZURE_SPEECH_REGION) {
  $voices = 'ko-KR-SunHiNeural', 'ko-KR-InJoonNeural', 'ko-KR-HyunsuMultilingualNeural'
  foreach ($v in $voices) {
    Write-Host "Azure $v"
    $ssmlOf = { param($xs) "<speak version='1.0' xml:lang='ko-KR'><voice name='$v'>" + (($xs | ForEach-Object { Esc $_ }) -join "<break time='450ms'/>") + '</voice></speak>' }
    $chunks = Split-Chunks $lines 8000 { param($xs) Utf8Len (& $ssmlOf $xs) }
    if ($DryRun) { Write-Host "  (미리 보기) 요청 $($chunks.Count)번"; continue }
    try {
      $parts = foreach ($c in $chunks) {
        ,(Post-Bytes "https://$($env:AZURE_SPEECH_REGION).tts.speech.microsoft.com/cognitiveservices/v1" @{
            'Ocp-Apim-Subscription-Key' = $env:AZURE_SPEECH_KEY
            'X-Microsoft-OutputFormat' = 'audio-24khz-96kbitrate-mono-mp3'
            'User-Agent' = 'treasure-tts-sample' } ([Text.Encoding]::UTF8.GetBytes((& $ssmlOf $c))) 'application/ssml+xml')
      }
      Save-Mp3 (Join-Path $out "azure-$($v -replace '^ko-KR-','').mp3") $parts; $made++
    } catch { Write-Host "  실패: $_" -ForegroundColor Yellow }
  }
} else { Write-Host 'Azure: 키 없음 (AZURE_SPEECH_KEY, AZURE_SPEECH_REGION) — 건너뜀' }

# ── 구글 Cloud TTS ──────────────────────────────────────
if ($env:GOOGLE_TTS_KEY) {
  $voices = 'ko-KR-Chirp3-HD-Aoede', 'ko-KR-Chirp3-HD-Charon', 'ko-KR-Neural2-A', 'ko-KR-Neural2-C'
  foreach ($v in $voices) {
    Write-Host "Google $v"
    $chirp = $v -like '*Chirp*'   # Chirp 목소리는 SSML을 안 받으므로 일반 글로
    $chunks = Split-Chunks $lines 4500 { param($xs) Utf8Len (($xs | ForEach-Object { Esc $_ }) -join ' <break time="450ms"/> ') }
    if ($DryRun) { Write-Host "  (미리 보기) 요청 $($chunks.Count)번"; continue }
    try {
      $parts = foreach ($c in $chunks) {
        $inp = if ($chirp) { @{ text = ($c -join "`n") } } else { @{ ssml = '<speak>' + (($c | ForEach-Object { Esc $_ }) -join ' <break time="450ms"/> ') + '</speak>' } }
        $json = @{ input = $inp; voice = @{ languageCode = 'ko-KR'; name = $v }; audioConfig = @{ audioEncoding = 'MP3' } } | ConvertTo-Json -Depth 5 -Compress
        $resBytes = Post-Bytes "https://texttospeech.googleapis.com/v1/text:synthesize?key=$($env:GOOGLE_TTS_KEY)" @{} ([Text.Encoding]::UTF8.GetBytes($json)) 'application/json; charset=utf-8'
        $res = [Text.Encoding]::UTF8.GetString($resBytes) | ConvertFrom-Json
        ,[Convert]::FromBase64String($res.audioContent)
      }
      Save-Mp3 (Join-Path $out "google-$($v -replace '^ko-KR-','').mp3") $parts; $made++
    } catch { Write-Host "  실패: $_" -ForegroundColor Yellow }
  }
} else { Write-Host 'Google: 키 없음 (GOOGLE_TTS_KEY) — 건너뜀' }

# ── 네이버 클로바 보이스 (NCP) ─────────────────────────────
if ($env:NCP_CLOVA_ID -and $env:NCP_CLOVA_SECRET) {
  $voices = 'nara', 'nminsang', 'vdain', 'vgoeun'
  foreach ($v in $voices) {
    Write-Host "Clova $v"
    $chunks = Split-Chunks $lines 1900 { param($xs) ($xs -join ' ').Length }   # 한 번에 2,000자까지
    if ($DryRun) { Write-Host "  (미리 보기) 요청 $($chunks.Count)번"; continue }
    try {
      $parts = foreach ($c in $chunks) {
        $form = "speaker=$v&format=mp3&speed=0&text=" + [Uri]::EscapeDataString(($c -join ' '))
        ,(Post-Bytes 'https://naveropenapi.apigw.ntruss.com/tts-premium/v1/tts' @{
            'X-NCP-APIGW-API-KEY-ID' = $env:NCP_CLOVA_ID
            'X-NCP-APIGW-API-KEY' = $env:NCP_CLOVA_SECRET } ([Text.Encoding]::UTF8.GetBytes($form)) 'application/x-www-form-urlencoded')
      }
      Save-Mp3 (Join-Path $out "clova-$v.mp3") $parts; $made++
    } catch { Write-Host "  실패: $_" -ForegroundColor Yellow }
  }
} else { Write-Host 'Clova: 키 없음 (NCP_CLOVA_ID, NCP_CLOVA_SECRET) — 건너뜀' }

# ── 일레븐랩스 (다국어 모델) ────────────────────────────────
if ($env:ELEVENLABS_KEY) {
  # 기본 제공 목소리 (다국어 모델로 한국어를 읽음). 한국어 목소리는 사이트의 Voice Library에서 골라 ID를 바꿔 넣을 수 있음
  $voices = @{ 'Rachel' = '21m00Tcm4TlvDq8ikWAM'; 'Adam' = 'pNInz6obpgDQGcFmaJgB' }
  foreach ($name in $voices.Keys) {
    Write-Host "ElevenLabs $name"
    $chunks = Split-Chunks $lines 2400 { param($xs) ($xs -join ' ').Length }
    if ($DryRun) { Write-Host "  (미리 보기) 요청 $($chunks.Count)번"; continue }
    try {
      $parts = foreach ($c in $chunks) {
        $json = @{ text = ($c -join "`n"); model_id = 'eleven_multilingual_v2' } | ConvertTo-Json -Compress
        ,(Post-Bytes "https://api.elevenlabs.io/v1/text-to-speech/$($voices[$name])?output_format=mp3_44100_128" @{ 'xi-api-key' = $env:ELEVENLABS_KEY } ([Text.Encoding]::UTF8.GetBytes($json)) 'application/json; charset=utf-8')
      }
      Save-Mp3 (Join-Path $out "elevenlabs-$name.mp3") $parts; $made++
    } catch { Write-Host "  실패: $_" -ForegroundColor Yellow }
  }
} else { Write-Host 'ElevenLabs: 키 없음 (ELEVENLABS_KEY) — 건너뜀' }

if (-not $DryRun) {
  Write-Host ''
  Write-Host "만든 샘플: $made 개 → $out"
  if ($made) { Invoke-Item $out }
}
