# FestiCore iOS

<div align="center">

<img width="150" alt="FestiCore 앱 아이콘" src="Projects/App/Resources/Assets.xcassets/AppIcon.appiconset/FestiCore-AppIcon-1024.png">

**축제를 위한 FestiCore iOS 앱**

![Platform](https://img.shields.io/badge/Platform-iOS-orange.svg)
![Swift](https://img.shields.io/badge/Swift-6-FA7343.svg?logo=swift&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-18.0+-34C759.svg)
![Architecture](https://img.shields.io/badge/Architecture-TCA-purple.svg)
![Tuist](https://img.shields.io/badge/Tuist-4.214.1-blue.svg)

[아키텍처](#아키텍처) · [빠른 시작](#빠른-시작) · [개발 명령어](#개발-명령어) · [테스트와 CI](#테스트와-ci) · [배포와 App Review](#배포와-app-review) · [개발 가이드](#개발-가이드)

</div>

## 프로젝트

FestiCore는 축제 목록, 공연 시간표와 현장 정보를 한곳에서 확인하는 iOS 앱입니다.

### 주요 기능

- 첫 설치 온보딩과 축제 목록·검색
- 축제 팩 다운로드·갱신과 오프라인 열람
- 라이브 보드, 알림함, 공연 시간표와 내 일정 저장
- 깃발 보드와 크루 참여
- 마이페이지와 공지·법적 문서
- ActivityKit 기반 Live Activity와 WidgetKit 확장

## 스크린샷

| 공연 시간표 | 깃발 보드 | 가는 길 |
| :---: | :---: | :---: |
| <img width="220" alt="공연 시간표 시뮬레이터 캡처" src="docs/release/assets/20261127/S02-A-basic-after.png"> | <img width="220" alt="깃발 보드 시뮬레이터 캡처" src="docs/release/assets/20261127/S09-I-scheduled-after.png"> | <img width="220" alt="가는 길 시뮬레이터 캡처" src="docs/release/assets/20261127/S11-directions-after.png"> |

2026년 11월 27일 시뮬레이터의 고정 테스트 상태에서 캡처했습니다. [디자인 검증 기록](docs/release/design-verification-20261127.md)

## 아키텍처

SwiftUI와 The Composable Architecture를 사용하는 Tuist 멀티모듈 프로젝트입니다. `AppCoordinator`가 Splash·온보딩·탭 전환을, `FestivalCoordinator`가 축제 화면 경로를 관리합니다.

`AppCoordinator`는 `Projects/App/Sources/Navigation/Main/`에서 액션 종류별 파일로 나뉩니다.

| 파일 | 역할 |
| --- | --- |
| `AppCoordinator.swift` | 의존성, State·Action, `body` |
| `AppCoordinator+AuthFlow.swift` | 로그인·가입 시트 상태, 대기 예약·요청 세대 메서드, 안내 문구 |
| `AppCoordinator+ViewAction.swift` / `+InnerAction.swift` / `+ScopeAction.swift` | `view`·`inner`·하위 화면 위임 액션 처리 |
| `AppCoordinator+Effects.swift` | `withHome` 헬퍼, 프로필 조회, 예약·계정·기기 Effect |

### 폴더 구조

~~~text
Projects/
├── App/                           # 앱 진입점, 설정, 테스트 플랜
├── Feature/
│   ├── FeatureAssembly/           # 화면 모듈 조립
│   ├── Bearer/                    # 깃발 화면
│   ├── Festival/                  # 축제 목록·라이브 보드·알림함
│   ├── Auth/                      # 로그인·가입
│   ├── Onboarding/                # 첫 설치 온보딩
│   ├── Profile/                   # 마이·알림·계정·잠금화면·공지
│   ├── Timetable/                 # 선택한 축제의 공연 시간표
│   └── Web/                       # 앱 내 법적 문서 웹뷰
├── Domain/
│   ├── AuthDomain/                # 인증 Entity·Repository·UseCase
│   ├── BearerDomain/              # 깃발 계약·구현
│   ├── FestivalDomain/            # 축제 계약·구현
│   ├── NoticeDomain/              # 공개 공지 계약·구현
│   ├── UserNotificationDomain/    # 내 알림함 계약·구현
│   └── TimetableDomain/           # 타임테이블 공개 값 타입
├── Service/
│   ├── API/                      # API 경로 상수
│   ├── APIEndpoint/              # API 경로·인증 정책
│   ├── ServiceAssembly/           # 서비스 의존성 조립
│   ├── FestiCoreAuth/             # 인증 세션과 토큰 갱신
│   ├── FestiCoreAnalytics/        # 분석·진단 SDK 연결
│   ├── FestiCoreConfig/           # Firebase 앱 설정
│   ├── FestiCoreDevice/           # 기기·Live Activity 등록
│   ├── FestiCoreFestivalCatalog/  # 축제 목록과 로컬 캐시
│   └── FestiCorePack/             # 축제 팩 동기화와 로컬 캐시
├── Core/
│   ├── CoreAssembly/              # Core 구현 조립
│   ├── FestiCoreNetwork/          # HTTP 클라이언트
│   ├── FestiCoreStorage/          # Keychain과 저장소
│   ├── FestiCoreLogger/           # 공통 로깅
│   └── FestiCoreUtility/          # 날짜 파싱·표시
├── UI/
│   ├── FestiCoreDesignKit/        # 디자인 토큰과 리소스
│   ├── FestiCoreSharedUI/         # 공통 UI
│   ├── FestiCoreAnimation/        # 애니메이션 표시 API
│   └── FestiCoreLiveActivity/     # 앱·위젯 공유 ActivityKit 타입
├── Extension/
│   └── FestiCoreNotificationService/ # 푸시 알림 서비스 확장
└── Widget/
    └── FestiCoreWidget/           # 잠금 화면·Dynamic Island 확장
~~~

각 폴더는 `Project.swift`에 등록된 모듈입니다.

### 의존성 흐름

~~~mermaid
flowchart TD
    App --> FeatureAssembly
    App --> ServiceAssembly
    App --> CoreAssembly
    FeatureAssembly --> Features["Feature modules"]
    FeatureAssembly --> Domains["Domain implementations"]
    FeatureAssembly --> ServiceAssembly
    Features --> DomainInterface["*Domain / Interface"]
    Features --> UI[UI modules]
    Domains --> DomainInterface
    Domains --> Repositories["Catalog · pack repositories"]
    Repositories --> Services["FestivalCatalog · Pack services"]
    ServiceAssembly --> Services
    ServiceAssembly --> CoreAssembly
    Services --> Network["FestiCoreNetwork / Interface"]
    CoreAssembly --> Network
    CoreAssembly --> Storage["FestiCoreStorage"]
~~~

- `FeatureAssembly`는 Auth·Bearer·Festival·Onboarding·Profile·Timetable·Web과 도메인 구현(공지·내 알림함 포함), `ServiceAssembly`를 연결합니다.
- 화면은 필요한 도메인·서비스의 Interface를 직접 의존하고, `ServiceAssembly`와 `CoreAssembly`가 라이브 구현을 조립합니다.
- 축제 목록·팩 UseCase는 Repository Interface를 사용하고, 구현은 축제 목록·팩 서비스에 캐시와 통신을 위임합니다.
- App은 Feature·Service·Core 조립 모듈과 앱에서 직접 사용하는 UI·설정 모듈을 참조합니다. 위젯과 알림 서비스는 앱에 포함되는 별도 타깃입니다.

### 의존성 주입

화면은 Point-Free Dependencies로 UseCase와 클라이언트를 참조합니다. 앱·확장과 테스트가 각 실행 환경에 맞는 구현을 주입합니다. [의존성 주입 규칙](.claude/docs/dependency-injection.md)

### 모듈 그래프

~~~bash
./make graph       # 전체 모듈 의존성 그래프
./make graph:prod  # 제품 모듈 의존성 그래프
~~~

현재 모듈 도식과 생성 방법을 확인할 수 있습니다. [아키텍처 그림](docs/architecture/README.md) · [Mermaid](docs/architecture/module-graph.mmd) · [SVG](docs/architecture/module-graph.svg)

## 기술 스택

| 영역 | 기술 |
| --- | --- |
| 언어·UI | Swift 6, SwiftUI |
| 상태 관리·내비게이션 | The Composable Architecture, TCAFlow |
| 프로젝트 | Tuist 4.214.1, Mise |
| 의존성 주입 | Point-Free Dependencies |
| 네트워크·저장소 | Alamofire, Keychain |
| 디자인·이미지 | FestiCoreDesignKit, Pretendard, SDWebImageSwiftUI, Kingfisher |
| Live Activity | ActivityKit, WidgetKit |
| 분석·진단 | Firebase Analytics(GA4), Mixpanel, Sentry, FestiCoreLogger |
| 테스트 | Swift Testing, Tuist Test Insights |

지원 환경은 iOS 18.0 이상의 iPhone입니다. 화면 변경 시 iPhone Duo의 접힌 상태와 펼친 상태를 모두 확인합니다.

## 빌드 환경

| 구성 | 용도 | 스킴 |
| --- | --- | --- |
| Stage | 로컬 개발, CI 테스트와 Stage TestFlight | `FestiCore-Stage` |
| Prod | 운영 TestFlight와 App Store 심사 후보 | `FestiCore-Prod` |

환경별 값은 `Config/Stage.xcconfig`와 `Config/Prod.xcconfig`에서 관리합니다. 설치와 설정 방법은 [개발 환경](docs/development.md)에 있습니다.

## 빠른 시작

### 요구사항

- Xcode 27.1과 iPhone Duo 시뮬레이터에서 사용할 iOS 런타임
- Mise
- 팀에서 발급한 `GoogleService-Info.plist`

### 설치

~~~bash
git clone https://github.com/FESTICORE/FestiCore-iOS.git
cd FestiCore-iOS
cp /path/to/GoogleService-Info.plist Projects/App/Resources/GoogleService-Info.plist
./make setup --no-open  # 도구 설치와 워크스페이스 생성
open FestiCore.xcworkspace
~~~

Xcode에서 `FestiCore-Stage` 스킴과 iPhone Duo 시뮬레이터를 선택합니다. [빠른 시작 가이드](docs/quick-start.md)

## 개발 명령어

~~~bash
./make generate                   # 준비된 의존성으로 워크스페이스 재생성
./make build                      # Stage 시뮬레이터 앱 빌드
./make test                       # Stage 테스트 플랜 전체 실행
./make cache                      # Tuist 외부 모듈 캐시 준비
./make module Feature NewFeature  # 새 Feature 모듈 생성 예시
~~~

모듈의 파일을 추가하거나 이동한 뒤에는 워크스페이스를 다시 생성합니다. 전체 명령은 `./make help`로 확인합니다. [개발 환경](docs/development.md)

## 테스트와 CI

| 워크플로 | 검증 |
| --- | --- |
| [PR Test Coverage](.github/workflows/ios-pr.yml) | Stage 테스트를 두 샤드로 나눠 실행하고 커버리지와 번들 결과를 PR에 보고 |
| [develop tests](.github/workflows/ios-develop-sharded-tests.yml) | develop의 분산 테스트 |

실행 상세, Tuist 결과 조회와 건너뛴 테스트 범위를 확인할 수 있습니다. [테스트와 CI 가이드](docs/testing-ci.md)

## 배포와 App Review

| 실행 경로 | 동작 |
| --- | --- |
| `develop` push | Fastlane `QA`로 Stage TestFlight에 업로드하고 내부·외부 베타 배포 경로를 실행 |
| `release` push (`develop` → `release` PR 머지) | 앱 설정(`appVersion` · Prod · Stage `FESTICORE_VERSION`)에서 버전을 읽어 일치를 검증하고 릴리스 노트를 자동 생성해 `prod_testflight`로 업로드, 내부 배포, 자동 심사 제출, 버전 태그와 GitHub Release 생성 |
| 수동 `stage` | 일반 브랜치에서 Stage TestFlight 업로드 및 내부·외부 베타 배포 |
| 수동 `prod` | 일반 브랜치에서 Prod TestFlight 업로드 및 내부 배포 |
| 수동 `submit_review` | `release` 브랜치에서 원본 업로드를 확인한 뒤 `submit_for_review` 실행 |

운영 배포 순서는 다음과 같습니다. `release/X.Y.Z` 브랜치는 더 쓰지 않습니다.

1. develop에서 `Config/Prod.xcconfig` · `Config/Stage.xcconfig`의 `FESTICORE_VERSION`과 `appVersion`을 배포할 버전으로 올리는 PR을 머지합니다.
2. `develop` → `release` PR을 만들고 일반 머지(merge commit)합니다. 브랜치는 지우지 않습니다.
3. `release` push로 iOS Deploy가 업로드·심사 제출·태그·GitHub Release를 진행합니다.

`release`는 PR로만 바꾸는 보호 브랜치입니다. 버전을 올리지 않고 머지하면 같은 버전의 재업로드로 처리돼 심사 후보와 버전 태그가 새 커밋으로 옮겨집니다.

릴리스 노트는 직접 쓰지 않습니다. App Store 새소식은 [`fastlane/release_notes.yml`](fastlane/release_notes.yml)의 `app_store.ko` 문구 중 하나를 버전 해시로 골라 `%{version}`을 채우므로, 같은 버전은 재업로드·재제출해도 같은 문구입니다. 원격에 현재보다 작은 숫자 버전 태그가 없으면 최초 릴리스로, 있으면 가장 큰 이전 태그를 비교 기준(조상 커밋이어야 함)으로 둔 후속 릴리스로 판별합니다. `develop`과 수동 `prod` TestFlight 안내는 같은 파일의 커밋 제목 카테고리 문구를 빌드 번호로 돌려 씁니다. GitHub Release 본문은 생성된 App Store 문구와 빌드 번호·배포 커밋·App Store Connect 링크입니다. 릴리스 업로드와 `submit_review`는 GitHub Actions 실행의 첫 번째 시도에만 허용됩니다. 업로드는 후보 SHA·버전·빌드 번호·노트 해시를 영수증에 남깁니다.

자동 심사는 App Privacy와 심사 조건을 확인한 승인 SHA 및 공개 정책 해시가 해당 릴리스와 일치할 때 진행합니다. 자동·수동 심사 모두 App Store Connect에서 같은 버전이 제출 준비 중(`PREPARE_FOR_SUBMISSION`)이어야 하며, 수동 출시(`MANUAL`), 콘텐츠 권리, 기본 카테고리, HTTPS 지원 URL과 수출 규정 답변이 준비돼 있어야 합니다. 후속 릴리스는 이전 공개 버전과 한국어(`ko`) 단일 로케일이 필요합니다. 제출 레인은 진행 중인 심사나 기존 제출 항목을 확인하고 정확한 처리 완료 빌드만 선택합니다. Apple 승인 후 운영자가 공개합니다.

수동 복구 전에는 App Store Connect에서 기존 심사 상태와 선택 빌드를 먼저 확인합니다. 첫 번째 시도에서 성공으로 완료된 원본 릴리스 실행의 `expected_sha`, `version`, `build_number`, `origin_run_id`를 `release` 브랜치의 새 `submit_review` 실행에 지정합니다. 그 사이 `release`가 다른 커밋으로 바뀌었으면 복구할 수 없습니다. [iOS Deploy](.github/workflows/ios-deploy.yml) · [Fastlane](fastlane/Fastfile) · [릴리스 노트 문구](fastlane/release_notes.yml)

## 개발 가이드

- [디자인 시스템](docs/design-system.md): 토큰 출처와 DesignKit 사용
- [Live Activity](docs/live-activity.md): 위젯 구성과 남은 화면·기기 검증
- [TCA 패턴](.claude/docs/ios-tca.md), [화면 전환](.claude/docs/navigation.md)
- [SwiftUI 패턴](.claude/docs/swiftui-patterns.md), [Swift 코딩 규칙](.claude/docs/code-convention.md)
- [의존성 주입](.claude/docs/dependency-injection.md), [개발 환경](.claude/docs/development-environment.md)

저장소 운영 규칙과 커밋 전 Swift 검사는 프로젝트 지침을 따릅니다. [CLAUDE.md](CLAUDE.md) · [AGENTS.md](AGENTS.md) · [커밋 전 검사](.claude/hooks/pre-commit-check.sh)

## 브랜치 전략

`feature/<작업명>` 브랜치에서 작업하고 `develop`으로 PR을 보냅니다. 검증된 PR은 스쿼시 머지합니다. 자세한 규칙은 [Git 워크플로](.claude/docs/git-workflow.md)에 있습니다.

기존 `1.0.0`은 심사에 제출한 커밋을 가리키는 lightweight 태그입니다. iOS Deploy는 Prod 업로드가 성공하면 접두사 없는 숫자 태그를 그 릴리스 커밋에 기록합니다. 같은 버전의 심사 후보를 다시 올리면 태그를 새 커밋으로 옮깁니다. 후속 릴리스는 이 태그 중 가장 큰 이전 버전을 비교 기준으로 씁니다. `docs/release/notes/1.0.0.md`는 최초 릴리스 기록으로만 남깁니다. [기존 태그](https://github.com/FESTICORE/FestiCore-iOS/tree/1.0.0)

## 문의

- [GitHub Issues](https://github.com/FESTICORE/FestiCore-iOS/issues)
- [GitHub Pull Requests](https://github.com/FESTICORE/FestiCore-iOS/pulls)
