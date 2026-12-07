# ElevSafe 로컬 시연 확인 (브랜치 `elevsafe-local-demo`)

녹화(.pcr)를 에뮬레이터로 재생해 ElevSafe 전체 흐름(B 신호 처리 → C 추적·판단 → 화면)을
**문 모형 없이 기본 레이더 모드**로 확인하는 방법입니다. 화면의 문 상태는 **B가 레이더로 추정한 값**입니다.
원격 화면(학교 서버)으로도 볼 수 있습니다.

```
[에뮬레이터 노트북]
  Radar Emulator ──TCP 29172──▶ ElevSafe 백엔드(B·C) ──ws 8080──▶ Bridge ──▶ [학교 서버] Relay ──▶ [화면 노트북] 브라우저
        │  폴더 선택                    ▲
        └──▶ %TEMP% 파일 ──▶ 회차 자동 스크립트(백엔드를 회차 cfg 로 재시작)
```

## 구성 요소와 출처

| 구성 | 출처 | 비고 |
|---|---|---|
| Radar Emulator | 이 브랜치 (jin-1031/sg-radar-tools main 35900c3 + ElevSafe 수정) | 아래 "에뮬레이터 수정 내용" |
| 회차 자동 스크립트 `elevsafe/elevsafe_round_auto.ps1` | 이 브랜치 | 백엔드를 켜고 끄기만 함 |
| ElevSafe 백엔드 `elevsafe_backend.exe` | ElevSafe main (#93·#95 포함) | 코드 수정 없음, 빌드만 |
| Bridge `deploy/bridge/bridge.js` | ElevSafe main | 그대로 사용 |
| Relay·웹페이지 | 학교 서버 (A 배포) | |
| 로컬 화면(선택) | ElevSafe `frontend/` | 서버 화면을 쓰면 없어도 됨 |

## 에뮬레이터 수정 내용 (왜 필요했나)

원본 에뮬레이터는 시연 확인에 맞지 않는 동작이 있었습니다.

- 장면을 켤 때마다 **시작 위치가 무작위** (`activateRecord` → `chooseRandomIndex`)
- Loop mode 기본값 `Random restart`: 끝나면 같은 녹화의 무작위 위치로 점프
- 장면을 바꿔도 **TCP 연결 유지** → 백엔드 B·C가 이전 장면의 트랙·낙상 상태를 그대로 들고 있음

→ 유령 점, 이전 장면 낙상이 이어짐, 부동(IMMOBILE)이 안 뜸 같은 현상이 생겼습니다. (오프라인으로 처음부터 돌리면 깨끗함)

| 파일 | 수정 |
|---|---|
| `core/playback_controller.*` | 장면은 항상 **0번 프레임부터**. Loop mode **`Stop at end`** 추가(기본값) |
| `device/mock_server.*`, `my_app.*` | 백엔드가 **새로 연결되면 0번부터 다시** 보냄. **장면이 바뀌면 연결을 끊음** → 백엔드(`--radar-reconnect`)가 새 세션(B·C 초기화)으로 다시 붙음 |
| `ui/window/control_window.cpp` | Open Folder 로 고른 폴더를 `%TEMP%\elevsafe_emulator_folder.txt` 에 기록 |

원래 Loop mode(`Random restart` 등)도 그대로 고를 수 있습니다.

## 준비 (처음 한 번)

1. **ElevSafe 백엔드 빌드** (main). VS 개발자 PowerShell, 저장소 루트에서:
   ```
   cmake -S . -B build-win -G Ninja "-DCMAKE_BUILD_TYPE=Release" "-DCMAKE_CXX_COMPILER=cl" "-DEigen3_DIR=<Eigen 설정 폴더>" "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
   cmake --build build-win --target elevsafe_backend
   ```
   → `build-win\backend\elevsafe_backend.exe`
   - PowerShell 에서는 `-D...=3.5` 처럼 점이 있는 인자를 **따옴표로 감싸야** 합니다.
   - CMake 4.x 에서는 `CMAKE_POLICY_VERSION_MINIMUM=3.5` 가 필요합니다.
   - Eigen 은 헤더만 있으면 되므로 `Eigen3Config.cmake` 를 직접 만들어 `Eigen3::Eigen` 을 정의해도 됩니다.
2. **배경 맵 4개**를 `ElevSafe\signal_processing\data\background\` 에 넣기
   (`elevator_3rd_bg.csv` ~ `elevator_6th_bg.csv`. 저장소에는 없음 → 팀 드라이브에서 받기)
   배경 맵이 없으면 벽·문 반사가 안 지워져 **유령이 많이 생깁니다.**
3. **녹화(.pcr)를 회차별 폴더에** 두기. 폴더 이름은 꼭 `r03`, `r04`, `r05`, `r06`
   ```
   D:\rec\r03\s4-4_t01.pcr  s3-1_t05.pcr  s3-4_t03.pcr
   D:\rec\r04\s0-2_t06.pcr
   D:\rec\r05\s4-3_t02.pcr  s4-5_t04.pcr  s4-1_t03.pcr  s1-6_t02.pcr
   D:\rec\r06\EV_s3-4_t05.pcr  EV_s4-6_t03.pcr
   ```
   경로에 한글·공백·괄호는 피하세요. (시연 장면 pcr 은 팀 드라이브 `ElevSafe 시연 pcr (12-07)`)
4. **이 브랜치 에뮬레이터 빌드** (VS 2022 기준. VS 2026 이면 `/p:PlatformToolset=v145` 추가)
   ```
   MSBuild .\sg-radar-tools.slnx /p:Configuration=Release /p:Platform=x64 /m
   ```
   → `bin\radar-emulator\radar-emulator.exe`
5. **Bridge 의존성** (ElevSafe 루트에서, Node.js 20 이상)
   ```
   npm.cmd install --prefix deploy\bridge --ignore-scripts
   ```
   `npm audit fix --force` 는 하지 마세요 (Bridge 의 `ws` 버전은 일부러 고정).
   PowerShell 에서 `npm` 이 보안 정책에 막히면 `npm.cmd` 를 쓰면 됩니다.

## 실행 (창 3개)

1. **회차 자동 스크립트** (창 1, 그대로 둠)
   ```
   powershell -ExecutionPolicy Bypass -File .\elevsafe\elevsafe_round_auto.ps1 -ElevSafeRoot D:\ElevSafe
   ```
2. **Bridge** (창 2, 원격 화면을 쓸 때만)
   ```
   $k = Read-Host "INGEST_KEY" -AsSecureString; $env:REMOTE_URL = "ws://<서버 주소>/ingest?key=" + [Net.NetworkCredential]::new('', $k).Password; Remove-Variable k; cd D:\ElevSafe\deploy\bridge; node bridge.js
   ```
   - 서버 주소와 키는 팀에서 따로 받으세요. **키를 화면·문서·채팅·명령 기록에 남기지 마세요.**
   - `remote connected` 가 나오면 서버 연결 성공. 백엔드가 켜지기 전에는 `local disconnected` 가 반복되는 게 정상.
3. **에뮬레이터** 켜기 → **Open Folder → `D:\rec\r05`** → **Default record** 로 장면 고르기
   - 창 1: `5차 백엔드를 켰어요` (백엔드 창이 새로 뜸)
   - 에뮬레이터 콘솔: `ElevSafe: client connected -> restart record from frame 0`
   - 창 2: `local connected`
4. **화면 노트북**: 브라우저로 서버 페이지 열기 (로컬 화면이면 `ElevSafe\frontend` 에서 `npm.cmd start`)

**장면 바꾸기**
- 같은 회차: Default record 만 바꾸면 자동으로 다시 연결되어 처음부터 재생
- 다른 회차: Open Folder 로 `r06` 등을 고르면 백엔드가 그 회차 cfg(= 배경 맵)로 자동 재시작
- 끝: 창 1 에서 Ctrl+C (백엔드도 같이 꺼짐), 창 2 Ctrl+C

## 주의

- **Launchpad 타일은 누르고 있는 동안만** 그 장면으로 바뀝니다. 장면 선택은 Default record 로.
- 재생 중 **앞으로 건너뛰지 마세요.** 시간이 튀면 추적·부동 시간이 처음부터 다시 셉니다.
- 회차와 cfg 가 다르면 배경 제거가 안 맞아 유령이 생깁니다. 폴더 이름(r03~r06)을 꼭 지켜 주세요.
- 문 모형·런처를 쓰는 구성(화면 문 = 모형 문 상태)은 ElevSafe `deploy/exhibit` 과 진님 `codex/exhibit-scenario-gate` 브랜치를 참고하세요.

## 잘 안 될 때

| 증상 | 확인 |
|---|---|
| 초반에 흐린 점·유령 | 원본 에뮬레이터를 쓰고 있지 않은지, 회차 폴더와 cfg 가 맞는지, 배경 맵이 있는지 |
| 이전 장면의 낙상이 이어짐 | 이 브랜치 에뮬레이터인지(장면 바꿀 때 콘솔에 `record changed -> disconnected clients`), 백엔드에 `--radar-reconnect` 가 있는지 |
| Bridge `local disconnected` 반복 | 백엔드가 켜져 있는지: `Test-NetConnection 127.0.0.1 -Port 8080` |
| 스크립트가 회차를 못 읽음 | 폴더 이름이 `r03`~`r06` 인지 |
| 에뮬레이터 빌드에서 v143 없음 | `/p:PlatformToolset=v145` (VS 2026) |
