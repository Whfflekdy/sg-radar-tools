# ElevSafe 로컬 시연 확인용 에뮬레이터 (브랜치 `elevsafe-local-demo`)

[jin-1031/sg-radar-tools](https://github.com/jin-1031/sg-radar-tools) main(35900c3)을 바탕으로,
ElevSafe 시연 장면을 **문 모형 없이 기본 레이더 모드**로 확인하기 위해 Radar Emulator를 조금 고친 브랜치입니다.
화면에는 B(신호 처리)가 레이더로 추정한 문 상태가 그대로 나옵니다.

## 왜 고쳤나

원본 에뮬레이터는 시연 확인에 맞지 않는 동작이 있었습니다.

- 장면을 켤 때마다 **시작 위치가 무작위** (`activateRecord` → `chooseRandomIndex`)
- Loop mode 기본값 `Random restart`: 끝나면 같은 녹화의 무작위 위치로 점프
- 장면을 바꿔도 **TCP 연결을 유지** → 백엔드 B·C가 이전 장면의 트랙·낙상 상태를 그대로 들고 있음

그래서 유령 점, 이전 장면 낙상이 이어지는 현상, 부동(IMMOBILE)이 안 뜨는 현상이 생겼습니다.
(오프라인으로 처음부터 순서대로 돌리면 깨끗함)

## 바꾼 것

| 파일 | 내용 |
|---|---|
| `core/playback_controller.*` | 장면은 항상 0번 프레임부터. Loop mode `Stop at end` 추가(기본값): 끝까지 한 번만 보내고 멈춤 |
| `device/mock_server.*`, `my_app.*` | 백엔드가 새로 연결되면 지금 장면을 0번부터 다시 보냄. 장면(Default record·Launchpad)이 바뀌면 연결을 끊음 → 백엔드(`--radar-reconnect`)가 새 세션(B·C 초기화)으로 다시 붙음 |
| `ui/window/control_window.cpp` | Open Folder 로 고른 폴더를 `%TEMP%\elevsafe_emulator_folder.txt` 에 적음 → 아래 스크립트가 회차 cfg 로 백엔드를 자동 재시작 |
| `elevsafe/elevsafe_round_auto.ps1` | 폴더 이름(r03~r06)을 보고 백엔드를 그 회차 cfg(= 배경 맵)로 다시 켬 |

원래 기능(`Random restart` 등)은 그대로 고를 수 있습니다.

## 준비

1. **ElevSafe 백엔드 빌드** (ElevSafe main, #93·#95 포함). 예: `D:\ElevSafe\build-win\backend\elevsafe_backend.exe`
2. **배경 맵 4개**를 `ElevSafe\signal_processing\data\background\` 에 넣기
   (`elevator_3rd_bg.csv` ~ `elevator_6th_bg.csv`, 저장소에는 없음 → 팀 드라이브에서 받기)
3. **녹화(.pcr)를 회차별 폴더에** 두기. 폴더 이름은 꼭 `r03`, `r04`, `r05`, `r06`
   ```
   D:\rec\r03\s4-4_t01.pcr ...
   D:\rec\r05\s4-3_t02.pcr ...
   D:\rec\r06\EV_s4-6_t03.pcr ...
   ```
   경로에 한글·공백·괄호는 피하기
4. **이 브랜치 빌드** (VS 2022 기준. VS 2026 이면 `/p:PlatformToolset=v145` 추가)
   ```
   MSBuild .\sg-radar-tools.slnx /p:Configuration=Release /p:Platform=x64 /m
   ```
   → `bin\radar-emulator\radar-emulator.exe`
5. **프론트**: `ElevSafe\frontend` 에서 `npm.cmd install` → `npm.cmd start` (화면이 `ws://127.0.0.1:8080/radar` 에 붙음)

## 사용 순서

1. 스크립트 켜기 (이 창은 그대로 둠)
   ```
   powershell -ExecutionPolicy Bypass -File .\elevsafe\elevsafe_round_auto.ps1 -ElevSafeRoot D:\ElevSafe
   ```
2. `bin\radar-emulator\radar-emulator.exe` 켜기
3. **Open Folder → `D:\rec\r05`** → 스크립트 창에 `5차 백엔드를 켰어요`
4. **Default record** 로 장면 고르기 → 백엔드가 붙으면 0번부터 재생
5. 같은 회차 안에서 장면 바꾸기: Default record 만 바꾸면 자동으로 다시 붙어 처음부터 재생
6. 다른 회차: Open Folder 로 `r06` 등을 고르면 백엔드가 그 회차 cfg 로 자동 재시작
7. 끝: 스크립트 창에서 Ctrl+C (백엔드도 같이 꺼짐)

**주의**
- Launchpad 타일은 **누르고 있는 동안만** 그 장면으로 바뀝니다. 장면 선택은 Default record 로.
- 재생 중 앞으로 건너뛰지 마세요. 시간이 튀면 추적·부동 시간이 처음부터 다시 셉니다.
- 시연 당일 문 모형·런처를 쓰는 구성은 진님 `codex/exhibit-scenario-gate` 브랜치(ElevSafe `deploy/exhibit`)를 참고하세요.
  그 구성에서는 화면 문이 문 모형 상태로 나옵니다.
