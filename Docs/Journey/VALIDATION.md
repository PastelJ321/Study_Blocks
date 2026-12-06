# Journey & Design Refinement 검증 · 2026-12-07

기존 `codex/journey-expansion` / PR #1 / HEAD `0ba44a2`의 구현을 보존하고 이어서 개선했다. 원격 main은 `c30b16c`로 확인했다. 기존 Release·태그·Downloads ZIP, 앱 ID·버전·저장 경로는 변경하지 않는다. 이전 12월 6일 QA 파일은 기존 `QA`/`Previews`에 남겨 두고 이번 결과는 `Refinement`에 분리했다.

## 빌드

Xcode 27.2, macOS 26.6.2 Apple Silicon에서 Debug와 Release 빌드 성공. 배포 대상 macOS 14, Release 바이너리 `x86_64 arm64` 확인. `codesign --verify --deep --strict`와 ZIP 무결성 검사 통과. Developer ID 공증은 하지 않은 로컬 서명 앱이다.

검토용 앱: `build/Journey/Refinement/Review/StudyBlocks.app`
검토용 ZIP: `build/Journey/Refinement/StudyBlocks-Journey-Refinement.zip`
SHA-256: 2a13f02dc06f6f3f344b30c54a22d666aa9e7d5efdb164f4f6bb861fd9d628ed

[Release 실행 보고](Refinement/QA/release-launch.json): 시작 오류 없음, 기존 강좌 12/30강과 다음 13강 로드. 이 보고의 `rendered`/창 메타데이터는 화면 캡처나 FPS 측정이 아니다.

## 자동 테스트

**58개 통과, 실패 0개**: 기존 학습 17, 집중 12, 기존 세계/호환성 12, 새 계획·그래프·마이그레이션 17. [전체 XCTest 결과](Refinement/QA/tests.log).

- 강의 완료→다음 강의, 마지막 강의→완강, 완료 취소, 일반 블록, 이월, 주간 학습량을 보존한다.
- 수 주 전/이후 날짜 이동, ID/원래 날짜/순서 유지, 이동 실패 롤백, 계획 취소/복원, 동일 강의 복원 충돌을 검사한다.
- 취소한 과제의 이월/주간 예정량 제외, 반복 한 발생분만 취소, 규칙 보존, 오래된 자동 제안으로 되살아나지 않음을 검사한다.
- 연결 그래프의 고유 ID·전체 연결성·항구 환승, 기차별 거리 차이, 철도→항로→철도와 세션 이동 구간의 일치를 검사한다.
- 처음 출발한 곳을 방문으로 남기고 기본 경로가 불필요하게 바로 되돌아가지 않음을 검사한다.
- 철도와 해상을 각각 200시간까지 5분씩 누적한다. 8시간 경계·유한 거리·다양한 환경·방문/풍경·이동 조각 수·교통수단 제약을 확인한다. 실제 200시간 동안 앱을 켜 둔 검사는 아니다.
- 체크포인트 중복 반영 방지, 집중/세계/이동 기록의 저장 실패 롤백, format 4 백업/복원과 취소 상태를 검사한다.
- 실제 V1/V2/V3 디스크 저장소를 현재 V4로 열어 기존 학습·집중·과목을 보존한다. V3의 옛 10개 발견 기록은 남고 새 지역은 미방문이다.

```sh
CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache" \
SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/ModuleCache" \
swift test --build-system native --disable-sandbox \
  --cache-path .build/cache --config-path .build/config --security-path .build/security
```

이 환경에서는 이전 작업에서 Desktop 경로의 Swift Build 후처리 대기를 확인했으므로 native 엔진을 사용했다. 이번에는 `swift test` 명령 자체가 정상 종료했다. native 엔진의 폐기 예정 경고와 격리 환경의 CoreData 알림 등록 경고는 로그에 보존했다.

## 저장소 재실행과 백업

검증 저장소는 `/private/tmp/StudyBlocks/build/Journey/Refinement` 아래에 두었다. 일반 사용자의 저장소에는 테스트 데이터를 넣지 않았다.

- [학습 쓰기/별도 프로세스 읽기](Refinement/QA/study-persistence.log): 강좌 1개, 완료 2강, 다음 3강, 완료 블록 2개, 주간 10/20 유지.
- [8시간 별도 프로세스 읽기/JSON 복원](Refinement/QA/long-persistence.log): 실제 저장소에 96회 체크포인트로 기록한 28,800초, 위치·방문·풍경·가상 거리·이동 조각·수학 과목·취소한 강의 계획·강좌 12/30강 유지. 같은 format 4로 복원한 뒤 다시 내보내 일치 확인. 기존 JSON 날짜 정밀도는 초 단위다.
- [종료 직전](Refinement/QA/recovery-write.json)과 [새 앱 프로세스](Refinement/QA/recovery-read.json)의 UUID와 8.490134583초가 같다. 재실행 후 일시정지, 오프라인 시간 제외, 잠자기 알림 주입 시 일시정지 확인.
- 실제 시스템 잠자기·Mac 재부팅을 수행한 것은 아니다.

## 실제 네이티브 조작

처음 잠금 해제된 동안 CUA로 검증용 앱을 직접 조작했다.

- 미적분 21강을 12월 7일에서 11월 23일로 이동. 계획 화면에서 2주 전 날짜를 선택해 확인했다.
- 과거 계획 카드 메뉴의 **오늘로 이동**으로 즉시 이동, ⌘Z로 11월 23일 복귀. 완료 20/26강·남은 6강·다음 21강은 유지됐다.
- 해당 계획 취소 후 할 일에서 제외, 기록의 취소 목록에서 복원. 학습 완료 기록은 생기지 않았다.
- 수학 자유 집중 시작→일시정지→시점 변경→재개→미니 창→44초에 종료. 같은 세션/시간을 유지하고 학습 완료를 바꾸지 않았다. 페리 외부·갑판·미니 화면을 실제로 확인했다.
- 일시정지 상태의 시점 변경이 화면에 즉시 그려지지 않는 문제를 발견해 정지 화면을 짧게 다시 그리도록 수정했다.

최종 시점 갱신 수정 이후에는 Mac이 다시 자동 잠금되어 재생 재검증을 마치지 못했다. [잠금 상태 자동 검사](Refinement/QA/native-smoke-locked.json)의 `animatedBeforePause:false`, `cameraTransitionApplied:false`를 성공으로 바꾸지 않았다. 항구에서 새 요트 세션 시작과 항로 선택, 시간/저장 실패 복구/미니 세션/숨김 시간/완료 독립성 검사는 통과했으나 잠금 상태의 1회 프레임은 활성 재생 성능의 증거가 아니다. 편집 시트의 최종 실기 조작과 다크 모드 실제 창 재생도 재확인 대상이다.

## 디자인과 장면 비교

학습 화면은 같은 1180×800 기준, 작은 창은 800/840×600 기준으로 SwiftUI 렌더를 비교했다. [변경 전](Refinement/Before), [변경 후](Refinement/After). 오늘·강좌·계획·기록의 라이트/다크, 좁은 창, 지도/일지 20개 최종 레이아웃을 확인했다. 여행 일지는 새 세계 테스트 기록을 사용하므로 이전의 빈 일지와 데이터까지 동일한 비교는 아니다. 이 파일들은 오프스크린 SwiftUI 렌더이며 전체 데스크톱 캡처가 아니다.

| 오늘 · 변경 전 | 오늘 · 변경 후 |
| --- | --- |
| ![이전 오늘](Refinement/Before/today-light.png) | ![개선 오늘](Refinement/After/today-light.png) |

| 좁은 계획 | 좁은 기록 · 다크 |
| --- | --- |
| ![주간 계획](Refinement/After/plan-compact.png) | ![기록](Refinement/After/history-dark-compact.png) |

| 이전 지도 | 연결된 세계 지도 |
| --- | --- |
| ![10개 지점](Refinement/Before/journey-map-light.png) | ![33개 장소](Refinement/After/journey-map-light.png) |

기존 8종×4시점 32개, 추가 특수 장면 4개, 새 세계 위치/사건 10개×큰/미니 20개를 SpriteKit으로 렌더했다. 철도·해상 각각 0/15/30/60/120/240/480분의 동일 세계 연속 이동도 14개 렌더했다. [차량 렌더 보고](Refinement/QA/render-report.json), [세계 사건](Refinement/QA/world-render-report.json), [8시간 연속 위치](Refinement/QA/sequence-report.json).

장면 검수에서 석교가 지면에 가리는 문제와 근거리 식생의 잘린 경계/중경 반복 이음새를 발견해 수정한 뒤 다시 렌더했다. [애니메이션 상태 검사](Refinement/QA/motion-report.json): 증기기관차/요트의 12초·42초 픽셀 차이, 움직임 줄이기의 고정 픽셀 확인. 실제 FPS 측정은 아니다.

| 들판의 석교 | 섬 사이 범선 갑판 |
| --- | --- |
| ![석교](Refinement/Renders/world-meadow-bridge.png) | ![갑판](Refinement/Renders/world-islands-deck.png) |

| 해안 전방 | 고원 원경 |
| --- | --- |
| ![전방](Refinement/Renders/world-coast-forward.png) | ![고원](Refinement/Renders/world-alpine-wide.png) |

## 성능과 남은 제한

- 숨김/가림/최소화에서 SKView를 멈추고, 미니(폭 600pt 미만) 또는 절전에서는 15fps, 기본은 30fps를 요청한다. 실제 프레임률 보장은 아니다. 세션 시계는 별도다.
- 5초 체크포인트는 전체 학습 테이블 재조회 대신 현재 세션/세계/이동 payload만 갱신한다. 지나간 렌더 노드는 정리하고 전환 스냅샷은 페이드/숨김 후 해제한다. 화면에 필요한 배경과 레이어를 사용한다.
- 장시간 활성 렌더링의 CPU/GPU·메모리 증가·배터리·발열은 이번 잠금 환경에서 충분히 측정하지 못했다. 수백 시간 시뮬레이션을 장시간 실기 성능 검증으로 제시하지 않는다. Intel/macOS 14 실기기도 미검증이다.
- 33개 장소와 22개 원화는 유한하다. 미시 환경의 색/배치/랜드마크 조합은 달라지지만 장기간에는 그림이 반복된다. 실제 자유 카메라·새 지형 자동 생성은 없다. 소형/대형 선박의 실내·갑판 계열은 공유한다.
- V4/format 4를 구버전 앱이 읽는 다운그레이드는 지원하지 않는다. 기존 JSON 백업을 보관해야 한다.
