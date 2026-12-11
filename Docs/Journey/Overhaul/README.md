# Study Blocks — Product & 2D Art Overhaul

기준은 `7043eaea5a2444eb9e74919c43a1d66027ed316e`의 깨끗한 로컬/원격 HEAD다. 기존 `codex/journey-expansion`과 Draft PR #1을 이어서 수정했다. main, 정식 Release, 태그, 번들 ID와 실제 사용자 저장소는 바꾸지 않았다.

## 학습 UI

`DesignSystem/`에 28/18/17/14/13/12pt 타이포그래피, 4/8/12/20/28pt 간격, 종이·표면·경계·선택 색상, 과목별 라이트/다크 팔레트, 버튼·편집 필드·진도 표시·반응형 레이아웃을 모았다. 실제 앱과 오프스크린 셸은 같은 사이드바와 workspace를 사용한다.

| 화면 | 변경 | 비교 자료 |
|---|---|---|
| 오늘 | 핵심/추가 구획, 분량 중심 블록 그리드, 완료 학습 접기, 빠른 입력 | [라이트](Previews/today-light.png) / [다크](Previews/today-dark.png) / [좁은 창](Previews/today-compact.png) |
| 강좌 | 과목별 서가, 완료 수와 전체 수·다음 진도·남은 강의·링크/추가 조작 분리 | [라이트](Previews/courses-light.png) / [다크](Previews/courses-dark.png) |
| 주간 계획 | 연결된 7열 보드, 과목 구성선, 미완료 우선 학습 미리보기, 선택 날짜와 목표 패널 | [라이트](Previews/plan-light.png) / [다크](Previews/plan-dark.png) / [좁은 창](Previews/plan-compact.png) |
| 기록 | 완료 시각과 과목·학습량의 편집식 ledger, 수강/풀이/복습 수량 분리 | [라이트](Previews/history-light.png) / [다크](Previews/history-dark.png) |
| 집중 여행 | 풍경·여행 설정과 세션 조작/다음 경유지를 나란히 배치, 좁으면 세로 배치 | [최종 화면](Previews/journey-home.png) |
| 지도 | 지도와 목적지 패널 분리, 범례, 확대/축소와 현재 위치 유지 | [라이트](Previews/journey-map-light.png) / [다크](Previews/journey-map-dark.png) |
| 여행 일지 | 날짜 축, 과목 집중량, 여정·발견·연결 학습의 완료 상태 | [라이트](Previews/journey-journal-light.png) / [다크](Previews/journey-journal-dark.png) |
| 강좌/학습 편집 | 스크롤 가능한 섹션과 라벨 위 입력란, 잘리던 긴 라벨 제거, 고정 저장/취소 영역 | 실제 Release의 sheet를 CUA로 확인 |
| 설정 | 화면/백업/앱 정보 분리, 소스 SHA·변경 여부·빌드 번호·시각 표시 | 실제 Release에서 라이트/다크·앱 정보 확인 |
| 앱 셸 | 주 학습 내비게이션과 여행 구분, 종이색 사이드바, 선택 상태·단축키·저장 상태 | 위 비교에 공통 포함 |

인강 블록은 강의 번호, 강좌 제목, 강사·플랫폼, 완료/전체·남은 강의·다음 강의를 분리한다. 문제 풀이와 복습/일반 학습은 문항·횟수·페이지 등 자기 분량을 표시하고 강의용 진도 영역을 사용하지 않는다. 핵심은 과목 종이색, 추가는 밝은 표면, 완료는 차분한 표면을 사용한다. 완료/취소/수정/날짜 이동/메뉴/드래그/집중 시작은 유지했다.

## 2D 렌더링 구조

- `Rendering/JourneyScene`: 세계 표본과 표시 상태를 받아 구도 전환, 고정 비율 viewport, 프레임만 관리한다.
- `Cameras/`: 객실·외부 철도·해상·원경/전방의 독립 composition을 구성한다.
- `ArtDirection/`: 원화 캐시, 환경별 레이어 선언, 마스크·수면·조명 재질을 관리한다.
- `Core/JourneyArtProfiles`: 원본 아틀라스 crop, 불투명 영역, 접촉점, 바퀴 중심, 연결점, 카메라 깊이/비율을 정의한다.
- `Diagnostics/`: opt-in 화면·장면·연속 프레임·실행/복구/성능 검사를 분리했다.

실제 3D 모델·메시·SceneKit·RealityKit·WebView를 사용하지 않는다. SpriteKit sprite와 crop, 2D 투시 샘플링 셰이더만 사용한다. 타이머와 SwiftData/세계 이동은 렌더 프레임에 의존하지 않는다.

창가는 8개의 별도 실내 원화와 `SKCropNode`의 실제 개구부로 만든다. 실내는 정지하고, 창 안의 독립 풍경만 세계 거리와 이동 방향으로 움직인다. 범선의 4개 창은 개별 pane 경로를 사용하며, 나머지는 원화 알파를 정리하는 마스크를 사용한다. 전체 화면 창틀 PNG 합성을 제거했다.

외부 철도는 새 railbed 원화의 레일 높이와 차량 접촉점을 같은 평면에 맞춘다. 교량은 레일 원화 일부의 **레일 접촉 UV**를 직접 anchor로 사용한다. 역은 별도 원화다. 증기는 회화적 plume 텍스처를 사용한다. 선박에는 수선 crop, 변형된 반사, 별도 항적 원화와 규모별 작은 roll을 적용한다.

원경은 계곡 철교·해안·농경 평원·섬 바다의 별도 회화 구도다. 전방은 산악/해안 원화, 소실점에 수렴하는 2D 투시 선로와 터널 입구를 사용한다. 1600×1000 기준 구도를 비율 유지해 표시하며 창 크기로 원화를 강제 늘리지 않는다.

[8종 차량](Previews/vehicle-overview.png) · [8개 실내](Previews/cabin-overview.png) · [전방/갑판](Previews/deck-forward-overview.png) · [대표 카메라](Previews/camera-overview.png)

## 제작한 아트

새 원화 **24개**: 객실 8, railbed/역/증기/항적 4, 독립 원경 4, 야간 2, 범선/페리 갑판 2, 전방 계곡/해안/선로 3, 터널 입구 1.

[제작 명세와 선택 결과](ART.md), [해상도·알파·시점·조명·SHA-256 목록](art-catalog.json), [차량 불투명 영역 측정](vehicle-alpha-bounds.json)을 함께 제공한다. Built-in ImageGen으로 제작한 이미지를 확대 검수하고, railbed의 비례와 객실 투명 영역을 수정했다. 외부 스톡·로고·음악·모델은 추가하지 않았다.

기존 기차/선박 아틀라스와 양질의 풍경·지도·교량·등대·요트/라이너 갑판은 유지했다. **차량 8종 전체를 새로 그렸다고 주장하지 않는다.** 기존 평면 창틀 3종과 전방 원화 2종은 교체 후 리소스에서 제거했다([목록](retired-art.json)).

## 데이터·기능

SwiftData 모델, V1–V4 migration, 저장 경로, JSON format 1–4, 진도 계산과 학습 완료 원본을 변경하지 않았다. Core의 기존 코드 변경은 렌더용 `WorldSceneSample.direction`과 왕복 방향 계산 2줄이다. 기존 33개 장소·44개 양방향 연결·4지역·8환경을 보존한다. 새 샘플 데이터는 명시적으로 지정한 `build/QA` 저장소에만 사용했다.

## 검증

자세한 실행 결과와 한계는 [VALIDATION.md](VALIDATION.md), 원시 JSON은 [Results](Results/)를 참고한다.

- 기존 58개 + 새 아트/접지/비율/에셋/왕복 방향 4개 = **XCTest 62개 통과**.
- 배포 교체/실패 롤백/알 수 없는 dist 파일 보존 **Python 3개 통과**.
- 별도 프로세스 저장/재읽기: 강좌 1, 완료 2/다음 3, 블록 2, 주간 10/20 복원.
- 집중 시작/일시정지/재개/저장 실패 재시도/환승/시점/미니 창/숨김/종료 검사 통과. 세션 종료 후 학습 상태 불변.
- 세션이 없는 정지 화면에서도 시점·조명 선택이 즉시 반영되도록 수정하고, 실제 앱 및 창별 렌더 상태 검사로 재확인했다.
- 비정상 종료 후 같은 세션 ID와 8.53초를 복구, 오프라인 시간 제외. 잠자기 **알림 모사**에서 일시정지 확인.
- Debug, Universal Release, arm64+x86_64, ad-hoc 서명·ZIP 무결성 검사 통과.
- `dist/StudyBlocks.app`을 실제 실행. QA 강좌 마지막 강의 완료→완강, ⌘Z→13/14·다음 14 복원 확인.

## 빌드·정리

공식 로컬 실행판은 `dist/StudyBlocks.app`, ZIP은 `dist/StudyBlocks-macOS.zip`이다. `./Tools/build.sh`가 Universal 빌드→스테이징→서명/아키텍처/ZIP 검사→해시/빌드 정보→안전 교체를 수행한다. 실패 시 이전 dist를 보존한다. Downloads 자동 복사를 제거했다. `build/`와 `dist/`는 Git에서 제외하며 release.yml도 dist를 참조한다.

[사전 파일 감사](artifacts-before.json)와 [실제 정리 내역](cleanup.json): 재생성 가능한 기존 앱·ZIP·DerivedData 16항목을 정리했다. 남는 앱은 공식 dist, 내부 Release(`build/DerivedData`), 내부 Debug(`build/QA/DerivedData`)다. 추적 중인 Downloads ZIP, 모든 과거 검증 저장소/백업과 프로젝트 외부 파일은 보존했다.

최종 소스 SHA·브랜치·dirty 여부·빌드 시각·아키텍처·서명·ZIP 해시는 `dist/build-info.json`과 설정 → 앱 정보에서 확인한다. 커밋된 소스에서 마지막 빌드를 다시 실행하며 기존 Release/태그는 게시하거나 덮어쓰지 않는다.
