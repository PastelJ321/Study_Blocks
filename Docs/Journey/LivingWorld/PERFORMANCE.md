# Release 성능 측정

## 환경과 방법

2026-12-11, Apple M5 / 10 CPU / 16GiB, macOS26.6.2(25G83). macOS의 **프로세스100% = 논리 코어1개** 기준이다. 실제 앱 프로세스의 getrusage CPU초 / monotonic wall초, task_vm_info RSS·physical footprint·rusage peakRSS, 블록 출력 카운터를 기록했다. 온도 상태는 ProcessInfo.thermalState다. RSS와 footprint는 서로 다른 메모리 지표다.

`PerformanceDiagnostics`는 `--store-path .../build/QA/...`와 명시적 opt-in에서만 작동한다. 5초 저장 간격은 그대로다. study 시나리오도 집중 세션은 진행 중이므로 앱 완전 idle 기준이 아니다. 정적 원화 생성·가속 로직 시뮬레이션·실제 창의 render callback을 구분한다.

SKScene update 콜백과 콜백 간 평균/p95/p99를 **창별로** 기록한다. 이는 실제 표시 FPS, GPU 완료 시간 또는 프레임 처리 CPU 시간이 아니다. 콜백 간격에는 스케줄링 지연과 가림 구간도 포함될 수 있다. 같은 앱에서 연속 렌더하는 renderer는 최대1개다. textureCacheEstimatedMiB는 캐시가 참조한 디코드 비용 추정으로 전체 CPU/GPU 메모리를 뜻하지 않는다.

## 이전 대비 비교의 한계

[기준 Release](Results/Baseline/performance.json)는 기존4899 소스에 계측만 적용해 15초 구간을 측정했다. immersive 한 구간은 CPU13.28%,27.0callback/s였으나 다른 대부분은 가려져0콜백이었다. 바이너리에 source SHA가 내장되지 않아 원시 기록의 source는 unrecorded다. 이전 Debug10.90/11.07%와 Release를 직접 비교하지 않는다.

초기 [After 시도](Results/After/performance.json)도 가려진 창 때문에 비교 기준으로 사용할 수 없다. 같은 데이터·구성·화면 노출의 완전한 전후 비교를 확보하지 못했으므로 **CPU가 몇% 개선됐다고 주장하지 않는다.** 구조적으로는 다중 동시 렌더를 제거하고, 조명/강수/micro seed rebuild를0회로 줄인 것을 별도 검사했다.

## 실제 공식 dist Release 표본

[원시 결과](Results/Release/performance.json), [측정 바이너리 정보](Results/Release/measured-build-info.json). 소스03eba23이며 당시 dirty는 보고 문서만 포함했다. 이후 변경된 제품 코드는 세계 설정 팝오버의 불투명 표면/글자 대비다. 이 수치를 새로운 최종 SHA의 독립 재측정 결과라고 표시하지 않는다.

각 단계는2초 안정화 후 약15초다. 창이 가려지거나 캡처/설정 조작이 겹친 값은 제품의 순수 활성 부하로 해석하지 않는다.

| 시나리오 | 구간초 | 프로세스 CPU | 가장 활발한 창 callback/s | RSS MiB | 상태 |
| --- | ---: | ---: | ---: | ---: | --- |
| study | 15.39 | 6.53% | 0.00 | 151.0 | 정적/가림 |
| home | 15.07 | 4.67% | 0.00 | 200.5 | 정적/가림 |
| immersive | 15.81 | 6.65% | 0.00 | 202.3 | 정적/가림 |
| mini | 15.01 | 6.59% | 0.00 | 206.2 | 정적/가림 |
| both | 15.73 | 4.70% | 0.00 | 194.5 | 정적/가림 |
| cabin-rain | 15.04 | 7.24% | 0.00 | 190.6 | 정적/가림 |
| city-night | 15.86 | 8.91% | 4.35 | 167.7 | 부분 가림 |
| camera-change | 15.00 | 7.45% | 0.00 | 228.3 | 정적/가림 |
| low-power | 15.13 | 18.00% | 15.13 | 245.8 | 활성(설정 조작 포함) |
| reduced-motion | 15.57 | 7.96% | 0.00 | 245.8 | 정적/가림 |
| still | 15.90 | 7.36% | 0.00 | 201.7 | 정적/가림 |
| minimized | 15.04 | 12.84% | 0.00 | 214.1 | 정적/가림 |
| hidden | 15.09 | 10.41% | 0.00 | 180.7 | 정적/가림 |

절전 구간의 콜백 간격은 평균65.50ms, p95 99.00ms, p99 166.64ms였다. 해당 구간에는 실제 CUA 설정 팝오버 조작이 포함되며 CPU18.00%는 목표3–5%를 충족하지 못했다. 일부 콜백 샘플은 창이 가려져 전체15초의 안정적인 활성 재생으로 인정하지 않는다. CPU5–10%, 절전3–5%, 안정적인30/60표시FPS 목표의 달성을 보장하지 않는다. peakRSS는296.70MiB, 구간 RSS 최대245.80MiB였다. 메모리350MiB 목표는 이 단기 표본 범위에서만 관측했다.

숨김/최소화와 비활성 프리뷰는0콜백이지만 CPU가0은 아니다. 실제 집중·5초 저장·메뉴바와 SwiftUI 상태가 계속 갱신된다. 장기 학습/여행 수만 레코드 fixture, 브라우저 영상 동시 재생 및 최악의 다중 창에서의 반응성은 미검증이다.

## 장시간 실행 시도

[중간 Release 원시 기록](Results/LongRun/long-run.json), [요약](Results/LongRun/summary.json). 초기 별도 [중단 기록](Results/long-run-interrupted.json)도 보존했다.

실행 wall 표본은 26.15분이지만, >10callback/s가 있는 유효 표본은 **4.01분 / 4구간**뿐이다. 나머지는 화면 잠금/가림 및 복구 후 일시정지 구간이었다. 이는30분 연속 활성 검수가 아니다. 유효구간 CPU의 단순평균은10.35%, 프로세스 peakRSS는248.50MiB였다. 이 중간 바이너리에는 최종 입자 밀도 감소·정적 프레임·고정 날씨 수정이 전부 포함되지 않는다.

실제8시간/4시간/1시간 활성 안정성, 메모리의 장기 단조 증가 여부는 미검증이다. 8,192시간 가속 시뮬레이션을 이 결과로 대신하지 않는다.

Time Profiler로 중간 Release 및03eba23 dist에 각각10초 attach했고 trace는 로컬 build/QA/LivingWorld에 보존했다. 스택 표본은 가림/유휴 구간이 섞여 hot-path 개선 비율의 근거로 쓰지 않는다. GPU usage/frame cost, 실제 표시 FPS, Energy Impact, 배터리 소모, 누수/Allocations의 장기 측정은 확보하지 못했다. thermal raw0(명목상 정상)은 온도·발열·배터리 수치를 대신하지 않는다. 디스크 블록 카운터는 저장 지연/실제 SSD바이트의 완전한 측정이 아니다.

## 재현

먼저 `./Tools/build.sh`로 공식 앱을 만든 뒤 화면 잠금을 해제하고 여행 창이 실제로 노출되어 있는지 확인한다. 사용자 데이터를 사용하지 않는다.

```zsh
mkdir -p build/QA/LivingPerformance
SB_PROBE_SECONDS=30 dist/StudyBlocks.app/Contents/MacOS/StudyBlocks \
  --store-path "$PWD/build/QA/LivingPerformance/Study.store" \
  --performance-probe "$PWD/build/QA/LivingPerformance"
```

장시간 미니 창(비/Balanced)은 아래와 같다. 초를3600/14400/28800으로 바꾸면1/4/8시간 유효 표본을 요청한다. 유효 구간은>10callback/s이며, 요청 시간+15분의 wall 한도가 지나면 미달 상태도 그대로 저장하고 종료한다. 항상 출력의 activeSeconds와 각 occlusion 상태를 확인한다. opt-in 활동 토큰은 idle display sleep만 방지하며 잠금 정책은 변경하지 않는다.

```zsh
SB_LONG_RUN_SECONDS=3600 dist/StudyBlocks.app/Contents/MacOS/StudyBlocks \
  --store-path "$PWD/build/QA/LivingPerformance/Long.store" \
  --performance-probe "$PWD/build/QA/LivingPerformance"
```

장시간 원시 결과는60초마다 atomic JSON으로 기록하며 세계/집중 저장은 기존5초 간격이다. 필요하면 같은 PID에 Time Profiler/Allocations/Metal System Trace를 붙여 창 노출·영상 동시 재생·GPU와 I/O를 추가 측정한다. 다른 앱을 병행하면 그 조건을 기록한다.
