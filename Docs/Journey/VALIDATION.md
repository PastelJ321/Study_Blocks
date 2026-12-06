# 2D Journey 검증 · 2026-12-06

검토 브랜치: `codex/journey-expansion`. 원격 main `c30b16c`와 기존 로컬 1.1.1 작업을 확인한 뒤 이어서 구현했다. 기존 Release·태그·다운로드 ZIP은 이번 변경에서 수정하지 않았다.

## 빌드와 실행

- Xcode 27.2 / macOS 26.6.2 / Apple Silicon에서 Debug·Release 빌드 성공.
- macOS 14.0 배포 대상, `arm64 x86_64` Universal 바이너리 확인.
- 최종 `build/Journey/Review/StudyBlocks.app` 실행: 시작 오류 없음, 격리된 저장소의 강좌 4개·학습 블록 10개 읽기 성공. [실행 보고](QA/release-launch.json)는 창 메타데이터이며 실제 화면 캡처를 의미하지 않는다.
- `codesign --verify --deep --strict` 통과. 로컬 서명이며 Developer ID 공증은 수행하지 않았다.
- 검토용 ZIP 압축 무결성 검사 통과. 버전 메타데이터는 기존 로컬 1.1.1을 유지했다. 새 정식 버전이나 Release는 게시하지 않았다.

검토용 산출물: `build/Journey/StudyBlocks-Journey-Review.zip` (약 22MB).
SHA-256: `347310adc8ec84c151c0dee5212b71de72408ea57baf112141864c8dd5efb61e`.

## 자동 테스트

**41개 통과, 실패 0개**: 기존 학습 로직 17개, 집중 세션 12개, 세계·과목·성취 12개. [전체 결과](QA/test-results.log).

- 강의 완료→다음 강의, 마지막 강의→완강, 완료 취소, 일반 블록, 이월, 주간 학습량.
- 단조 시계·일시정지·재개·시각 보정·한국 날짜 경계·재실행 오프라인 시간 제외.
- 세션과 블록 완료의 독립성, 중복 실행 차단, 저장 실패 롤백, 종료 중복 방지.
- 실제 V1·V2 디스크 저장소→V3 마이그레이션에서 학습·집중 데이터 보존.
- JSON 1/2/3 호환, 과목·세션·발견 시각 복원, 잘못된 백업 거부, 복원 실패 롤백.
- 세션·과목 간 위치 누적, 22분 철도 경계에서 항구 개방, 이후 해상 이동, 실시간 중복 합산 방지.
- 장소 도착의 세션 귀속·시계 순서 변경·백업 후 보존, 발견 시각의 중복 방지.
- 과거 5일 연속 여행 성취 보존, 실제 집중 시간이 없는 탈것 선택을 이용 성취에서 제외.

기존 `Tools/test.sh`로 39개까지 통과한 뒤 최종 검사를 추가했다. 이 Mac에서는 SwiftPM 기본 Swift Build 엔진의 일부 후처리 프로세스가 Desktop 작업 디렉터리 접근에서 대기했다. 최종 코드는 native 엔진으로 컴파일·링크한 동일 XCTest 번들을 직접 실행했다. 테스트를 생략하거나 소스를 바꿔 통과시키지 않았다.

```sh
swift test --build-system native --disable-sandbox --cache-path .build/cache --config-path .build/config --security-path .build/security
# 이 환경에서 후처리가 대기해 아래 번들을 /private/tmp 작업 디렉터리에서 직접 실행
study_repo="$PWD"
(cd /private/tmp && xcrun xctest "$study_repo/.build/arm64-apple-macosx/debug/StudyBlocksPackageTests.xctest")
```

최신 native 빌드의 `PersistenceProbe`도 별도 프로세스로 쓰기·읽기를 실행해 `WRITE_OK`, `READ_OK`를 확인했다. 강좌 1개, 완료 2강, 다음 3강, 블록 2개, 주간 10/20이 일치했다.

## 네이티브 세션 검사

Debug 전용 검사와 실제 프로세스 재실행을 격리된 `/private/tmp/StudyBlocks/build/Journey` 저장소에서 수행했다. 기존 사용자 저장소와 실행 중인 기존 앱은 변경하지 않았다.

- [세션 검사](QA/native-smoke-locked.json): 시작·일시정지·재개·저장 실패→일시정지·저장 재시도·기차→배 변경·시점 변경·미니 창·숨김 중 시간 유지·한 번만 종료·과목 저장·블록 상태 유지 확인.
- [종료 전 기록](QA/recovery-write.json)과 [재실행 기록](QA/recovery-read.json): 저장된 8.535초와 UUID가 동일하며 일시정지로 복구. 꺼져 있던 시간 제외. 잠자기 알림을 주입했을 때 일시정지되는 것도 확인.
- 실제 시스템 잠자기·재부팅을 수행한 것은 아니다.

## 렌더링과 가독성

- 8종 × 4시점 = **32개 SpriteKit 오프스크린 렌더**, 추가 야간·항구·호수·산악 장면 4개. [렌더 보고](QA/render-report.json).
- 기차·요트의 서로 다른 시각 12초/42초는 이미지가 달라지고, 움직임 줄이기에서는 이미지가 같음을 확인. [결과](QA/motion-report.json). 실제 디스플레이 재생률 검사는 아니다.
- 오늘·강좌·계획·기록의 라이트·다크 및 800/840pt 작은 창 등 SwiftUI 레이아웃 10개 렌더. 지도·여행 일지의 라이트·다크 레이아웃 4개 추가 확인.
- 작은 창의 인강 제목과 완료/전체·남은 강의·다음 강의, 연결형 주간 날짜, 카드 배경 대비 확인.
- [미리보기 폴더](Previews)에는 SpriteKit 장면과 SwiftUI 컴포넌트 렌더를 담았다. 실제 전체 데스크톱 스크린샷과 구분한다.

| 탈것 구분 | 시점 비교 |
| --- | --- |
| ![탈것 8종](Previews/vehicle-overview.png) | ![내부·외부·전방·갑판](Previews/camera-overview.png) |

| 학습 라이트 | 학습 다크 |
| --- | --- |
| ![오늘](Previews/today-light.png) | ![오늘 다크](Previews/today-dark.png) |

| 주간 계획 | 연결 지도 |
| --- | --- |
| ![계획](Previews/plan-light.png) | ![세계 지도](Previews/journey-map-light.png) |

## 남은 확인과 한계

- Mac이 잠겨 있어 CUA의 실제 창 캡처와 연속 애니메이션 확인을 완료하지 못했다. 잠금 상태의 프레임 콜백은 0~1회였으며, 이를 정상 재생 또는 숨김 최적화의 성능 증거로 사용하지 않는다. 원본 검사 보고의 `animatedBeforePause: false`를 그대로 보존했다.
- 잠금 해제 후 실제 큰 창·미니 창에서 재생/전환/가림/최소화, 마우스·키보드 조작을 다시 확인해야 한다.
- 실제 잠자기·재부팅, 장시간 활성 렌더링, 배터리·발열, Intel 및 macOS 14 실기기 검증은 남아 있다. 요청 프레임률 30/15를 실제 FPS 측정치로 제시하지 않는다.
- 지도는 10개 지점이며, 원화 레이어는 반복된다. 무한 지형·고유 장면을 계속 생성하는 구조는 아니다. 선박 갑판은 소형/대형 두 계열을 공유한다. 차량별 추가 실내 원화와 더 긴 노선은 후속 확장 대상이다.
- 구버전 앱은 새 스키마/JSON 3을 읽는 용도로 지원하지 않는다. 호환성 범위는 [JOURNEY.md](../../JOURNEY.md)에 명시했다.
