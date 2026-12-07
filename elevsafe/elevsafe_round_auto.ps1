# elevsafe_round_auto.ps1
# 에뮬레이터에서 Open Folder 로 회차 폴더(...\r03 ~ r06)를 고르면
# ElevSafe 백엔드를 그 회차 cfg(= 그 회차 배경 맵)로 자동으로 다시 켠다.
#
# 필요: 이 브랜치(elevsafe-local-demo)로 빌드한 radar-emulator.exe
#       (폴더를 고르면 %TEMP%\elevsafe_emulator_folder.txt 에 경로를 적음)
#
# 실행 예:
#   powershell -ExecutionPolicy Bypass -File .\elevsafe\elevsafe_round_auto.ps1 -ElevSafeRoot D:\ElevSafe
# 끝낼 때는 Ctrl+C (백엔드도 같이 꺼짐)

param(
    # ElevSafe 저장소 위치 (signal_processing\config 와 백엔드 빌드가 있는 곳)
    [string]$ElevSafeRoot = $(if ($env:ELEVSAFE_ROOT) { $env:ELEVSAFE_ROOT } else { "D:\ElevSafe" }),
    # 백엔드 exe. 비우면 ElevSafeRoot 아래 build-win / build-integrated 에서 찾음
    [string]$BackendExe = ""
)

$marker = Join-Path $env:TEMP "elevsafe_emulator_folder.txt"
$cfgs   = @{ "3" = "elevator_3rd.cfg"; "4" = "elevator_4th.cfg"; "5" = "elevator_5th.cfg"; "6" = "elevator_6th.cfg" }

if (-not (Test-Path $ElevSafeRoot)) { Write-Host "ElevSafe 저장소를 못 찾았어요: $ElevSafeRoot  (-ElevSafeRoot 로 지정)"; exit 1 }
if (-not $BackendExe) {
    $cands = @("build-win\backend\elevsafe_backend.exe", "build-integrated\backend\Release\elevsafe_backend.exe",
               "backend\build-websocket-integration\Release\elevsafe_backend.exe")
    foreach ($c in $cands) { $p = Join-Path $ElevSafeRoot $c; if (Test-Path $p) { $BackendExe = $p; break } }
}
if (-not $BackendExe -or -not (Test-Path $BackendExe)) { Write-Host "백엔드 exe 를 못 찾았어요. -BackendExe 로 지정해 주세요"; exit 1 }

$bgDir = Join-Path $ElevSafeRoot "signal_processing\data\background"
foreach ($r in $cfgs.Keys) {
    $bg = Join-Path $bgDir ("elevator_{0}_bg.csv" -f @{ "3" = "3rd"; "4" = "4th"; "5" = "5th"; "6" = "6th" }[$r])
    if (-not (Test-Path $bg)) { Write-Host "주의: 배경 맵 없음 $bg  (없으면 유령이 많이 생김)" }
}

Write-Host "백엔드: $BackendExe"
Write-Host "에뮬레이터에서 Open Folder 로 r03 ~ r06 폴더를 고르세요. (끝내기: Ctrl+C)"

$proc = $null
$last = $null
try {
    while ($true) {
        if (Test-Path $marker) {
            $folder = (Get-Content $marker -Raw).Trim()
            $stamp  = (Get-Item $marker).LastWriteTimeUtc.Ticks
            $key    = "$folder|$stamp"
            if ($key -ne $last) {
                $last = $key
                $leaf = Split-Path $folder -Leaf
                $m = [regex]::Match($leaf, 'r0?([3-6])$')
                if (-not $m.Success) {
                    Write-Host "폴더 이름에서 회차를 못 읽었어요: $leaf  (r03 ~ r06 폴더를 골라 주세요)"
                } else {
                    $r = $m.Groups[1].Value
                    if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force; $proc.WaitForExit() }
                    $cfg = "signal_processing\config\" + $cfgs[$r]
                    $argList = @("127.0.0.1", "29172", "--signal-config", $cfg, "--websocket", "--ws-bind", "127.0.0.1", "--ws-port", "8080",
                                 "--lost-display", "--radar-reconnect", "--radar-reconnect-eof")
                    $proc = Start-Process -FilePath $BackendExe -ArgumentList $argList -WorkingDirectory $ElevSafeRoot -PassThru
                    Write-Host ("[{0}] {1} → {2}차 백엔드를 켰어요 (cfg: {3})" -f (Get-Date -Format "HH:mm:ss"), $folder, $r, $cfg)
                }
            }
        }
        Start-Sleep -Milliseconds 500
    }
}
finally {
    if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force; Write-Host "백엔드를 껐어요" }
}
