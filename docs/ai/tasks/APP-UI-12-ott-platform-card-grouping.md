# APP-UI-12 · 같은 OTT 작품·공개 슬롯을 플랫폼 통합 카드로 표시

- requirement ID / acceptance 버전·digest: PROD-006 / GD-006, acceptance SHA256 `c4906283810c8b378800b67930028685a41b6a051923ea9f9415346b2d657063` (draft).
- 상태: 구현·dev/main 병합 완료; 독립 검증 대기.
- 담당 세션 식별명 / 인계 시 담당 해제 여부: Codex; 미해제.
- 기준 저장소별 HEAD / branch / dirty 상태: app `51deefce5af00154b9ddae96cbc81183074b1ea4` (`origin/dev`), backend `63a3cd10187007e67fb2583341a64b6dc683078e` (`main`, 사용자 변경 파일 있음), verifier `b93fd70ad582fa07c2a2409855d2fbf481c26c6a` (`main`, clean).
- 작업 브랜치·worktree / 동시에 수정하는 작업과 겹치는 파일: `codex/ott-multi-platform-card`, `/Users/dojoohwan/.codex/worktrees/codex/ott-multi-platform-card/godieor-app`. 기본 app checkout의 미커밋 변경과 분리.
- 작업 카드 원본 위치: app `docs/ai/tasks/APP-UI-12-ott-platform-card-grouping.md`.
- 사용자에게 달라지는 동작: 작품 ID와 OTT 공개 슬롯이 같으면 한 카드에 여러 플랫폼 아이콘을 표시한다. 상세에서는 각 제공처의 원본 일정을 선택할 수 있다.
- 변경 범위와 완료 조건: 달력과 포스터 피드 카드만 UI에서 그룹화한다. 이벤트 ID·출처·서비스별 날짜/시장/상태 및 찜 저장 구조는 유지한다. 다른 작품 ID, 공개일/시각, 분류, 지역, 상태, 출처가 다르면 분리한다.
- 사용자 확정 사항 / 구현 제안: 사용자는 같은 작품의 여러 플랫폼 일정을 한 카드의 복수 아이콘으로 표시하길 원함. 표시 계층에서만 묶고 backend 이벤트를 병합하지 않는 구현을 제안.

## 가정·경계 조건

- 그룹 키는 contentId, OTT 분류, ReleaseTime 전체 값, 상태, dataOrigin, releaseMarket, venueCountry를 포함한다. 서비스만 그룹 키에서 제외한다.
- 날짜/시각이 unknown이거나 contentId/services가 없으면 기존처럼 개별 카드로 남긴다.

## 구현·자체 검사

| 실제 명령 | 종료 코드 | 관찰 결과 | 로그/파일 |
|---|---:|---|---|
| `swiftc -swift-version 6 -module-cache-path /private/tmp/godieor-swift-module-cache ios/GODIEOR/PublicAPI.swift tests/ReleaseCardChecks.swift -o /private/tmp/godieor-release-card-checks` | 0 | 그룹 검사 실행 파일 컴파일 성공 | `/private/tmp/godieor-release-card-checks` |
| `/private/tmp/godieor-release-card-checks` | 0 | 기존 게임 그룹 회귀와 OTT 플랫폼/슬롯 분리 검사 통과 | stdout `Release card grouping checks passed` |
| `xcodebuild -quiet -project ios/GODIEOR.xcodeproj -scheme GODIEOR -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath /private/tmp/godieor-ott-derived CODE_SIGNING_ALLOWED=NO build` | 0 | unsigned iOS Simulator 빌드 성공. sandbox 실행은 CoreSimulator macro service 접근 제한으로 실패해 승인된 로컬 실행에서 성공. | DerivedData `/private/tmp/godieor-ott-derived` |
| `git diff --check` | 0 | 최종 문서·코드 변경 whitespace 검사 성공 | - |
| verifier `./scripts/runner` prepare-only | 3 | report `ERROR`; 모든 check가 `SKIPPED`, 독립 검증 결과가 아님 | `/private/tmp/godieor-ui11-verifier-prepare-20261208-r2/report.md` |
| `xcodebuild -quiet -project ios/GODIEOR.xcodeproj -scheme GODIEOR -configuration Release -destination 'generic/platform=iOS' -derivedDataPath /private/tmp/godieor-ott-device-derived CODE_SIGNING_ALLOWED=NO build` | 0 | main 병합 소스의 iOS 기기용 unsigned Release `.app` 생성. 기기 서명·설치는 되지 않음. | `/private/tmp/godieor-ott-device-derived/Build/Products/Release-iphoneos/GODIEOR.app` |
| `xcrun devicectl list devices` | 1 | CoreDeviceService 초기화 timeout으로 연결 기기 확인 불가 | - |

## 독립 검증 handoff

- app base SHA: `51deefce5af00154b9ddae96cbc81183074b1ea4`; implementation commit: `d0e42b2952948e1cfb848f5aac0169b712b4f4e8`.
- backend base/head SHA: `63a3cd10187007e67fb2583341a64b6dc683078e`; backend는 변경하지 않음. 로컬 main에 사용자 변경 파일이 있어 그대로 보존.
- API 계약 `0.1.0-draft.5`; migration 불변. acceptance digest `c4906283810c8b378800b67930028685a41b6a051923ea9f9415346b2d657063`.
- 검사 범위: app-only.
- verifier SHA/dirty 상태: `b93fd70ad582fa07c2a2409855d2fbf481c26c6a`, clean. 독립 runner 결과 대기.
- 미실행 필수 검사: 독립 verifier 실행 및 실기기 화면 확인. verifier 준비 전용 실행은 report `ERROR`이며 모든 단계가 `SKIPPED`; 구현 검증으로 간주하지 않는다. 전체 runner를 실행할 Node 24가 이 Mac에 없고 설치된 Node는 20.20.2다. 시뮬레이터 UI screenshot도 런타임 서비스가 연결되지 않아 미확인.
- push/merge: 구현 PR [#33](https://github.com/joobang/godieor-app/pull/33)을 2026-12-08 `dev`에 merge SHA `360f4e5fe02862f2823e3ceb0c43b2a3ba0c7d90`으로 반영. 릴리스 PR [#34](https://github.com/joobang/godieor-app/pull/34)을 `main`에 merge SHA `b960b51465bf3bc0f4b1344f783530c315e6ca25`로 반영. 두 PR에 연결된 GitHub Actions workflow run/status는 조회되지 않음.

## 다음 개발 세션 인계

- 중단 위치 / 변경 파일·미커밋 상태: 구현 및 main release 완료. 최종 main `b960b51465bf3bc0f4b1344f783530c315e6ca25`; 현재 문서 보정 branch `codex/ott-release-record`.
- 실제 실행한 검사: `git diff --check` 0, ReleaseCardChecks 성공, unsigned iOS Simulator Debug 및 unsigned iOS device Release build 성공. 독립 runner 준비 report는 ERROR/all SKIPPED이며 서명 설치·실기기 UI 확인은 미실행.
- 미해결 문제·가설: 날짜/시각/시장/상태가 다른 플랫폼 이벤트는 별도 카드로 유지한다. 운영 데이터는 변경하지 않는다.
- 다음 행동과 완료 조건: 별도 Node 24 실행기를 확보해 고정 SHA verifier runner를 실행하고, iPhone 설치와 UI 확인은 CoreDevice 연결 및 유효한 기기 서명이 가능할 때 진행한다.
- 웹 논의 반영: 2026-12-08 사용자 요구—동일 작품 ID의 OTT 복수 플랫폼을 하나의 카드에서 아이콘으로 표시.
- status.md·원본 정책/ADR·관련 README 갱신 여부: app status/handoff 작업 요약 추가. backend/verifier의 공통 사본은 아직 동기화하지 않음. 제품 정책은 변경하지 않음.
- 최종 앱 릴리스 SHA: `b960b51465bf3bc0f4b1344f783530c315e6ca25`; 이 문서 결과 기록은 별도 PR로 반영.

## 결정·학습 기록

- ADR: 해당 없음. 기존 `ReleaseCard` 표시 계층 확장.
- 학습: 해당 없음. 단일 UI 그룹 키 보완이며 별도 기술 해설 주제는 만들지 않음.
- 기록 갱신 필요: 같은 콘텐츠 ID가 같아도 공개 슬롯이 다르면 UI에서 합치지 않는다는 범위를 유지.
- 학습 해설: 신규 해설 불필요.
- 사용자에게 남길 학습 질문: 없음.
