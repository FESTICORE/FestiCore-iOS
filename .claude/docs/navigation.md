# 화면 전환

앱은 `FestiCoreApp`에서 `AppCoordinator` Store를 만들고 `AppCoordinatorView`를 표시한다. 루트 화면 전환은 `AppCoordinator.State`의 enum case와 `store.state` 분기가 담당한다.

`AppCoordinator`는 Splash, Onboarding, Home의 루트 전환을 enum 상태로 관리한다. `SplashFeature`는 애니메이션과 함께 `appUpdateUseCase`로 App Store 최신 버전을 확인하고, 둘 다 끝나야 `presentHome`을 보낸다. 새 버전이 있으면 `FCAlertState.appUpdate` 팝업을 띄운다. "지금 업데이트"는 App Store 앱 페이지를 열고 스플래시에 머문다. "나중에 할게요"는 원래 시작 흐름을 잇는다(Attendance_iOS와 같은 선택 업데이트). 조회 실패·결과 없음은 팝업 없이 진행한다. 탭 안에서 다른 화면으로 이동할 때는 App 계층의 Coordinator가 `TCAFlowRouter` 경로를 소유한다. Feature의 View에서 `NavigationStack`이나 `fullScreenCover`로 상세 화면을 직접 열지 않는다.

`FestivalCoordinator`는 축제 목록을 루트로 두고 라이브 보드와 알림함을 `push`한다. 뒤로 가기는 경로를 `goBack()`으로 닫는다. 기수 보드처럼 화면 전체를 덮는 목적지만 `presentCover`를 사용한다.

타임테이블의 일정 선택 화면은 `TimetableCoordinator`가 `TimetableFeature.destination`을 경로로 투영해 `push`한다. 경로 상태를 따로 저장하지 않는다. 화면이 뒤로 이동하면 Router 액션을 기존 `destination.dismiss`로 전달해 자식 효과의 수명을 유지한다. `MainTabCoordinator`는 기존 `.timetable` 입력을 자식 Coordinator로 전달한다.

마이 화면은 `ProfileCoordinator` 안에서 `ProfileFeature`를 한 번만 조립한다. `MainTabCoordinator`의 계정 입력, 팝업, Router 액션은 모두 `.profileCoordinator`를 거치며 로그인·로그아웃 요청 같은 delegate만 부모로 전달한다. 상세 경로는 기존 `ProfileFeature.destination`에서 계산하고 뒤로 가기는 `destination.dismiss`로 처리한다.

가입 약관 웹은 `SignUpFlowCoordinator`가 가입 화면에서 `push`한다. 가입을 마치면 같은 가입 스택에 기수 여부(S14 C) → 깃발 등록(D, 저장 완료 E는 같은 화면 상태)을 이어 `push`한다. 마이에서 여는 기수 설정(S14 D·S13 F~I·S10·S09)은 `ProfileCoordinator` 스택에 `push`한다. 두 스택 모두 `BearerEntryCoordinator.State`를 갖고 경로를 이어 붙여 투영하며, 화면 액션은 `BearerEntryCoordinator`로 넘긴다. 기수 흐름은 전체 화면 덮기를 쓰지 않는다. Figma 시안과 달리 적용한 화면 전환은 아래에 정리했다. URL은 앱의 API 호스트와 백엔드 공개 법적 문서 경로 `/api/v1/legal/terms`, `/api/v1/legal/privacy`를 조합한다. 예매 외부 링크와 앱 안의 법적 문서는 서로 다른 전환 정책을 따른다.

새 화면 전환은 실제 경로 상태, 자식 액션 전달, 뒤로 가기, 탭바 표시, 계정 변경 시 경로 정리를 테스트한다.

## Figma 전환과 다르게 적용한 결정

- S00 검색은 축제 목록 안의 화면 상태로 유지한다.
- S01 빈 크루 카드에서 크루 만들기 화면은 전체 화면으로 push한다.
- S14 첫 진입 로그인과 가입 시트는 계정 상태에 따라 별도로 연다. 로그인 시트에서 이어지는 가입은 기존 시트 전환 정책을 따른다.
- S14 B에서 기수 여부 C, 등록 D를 한 스택에서 push한다. 저장 완료 E는 등록 화면의 완료 상태로 표시한다.
- 마이의 기수 등록, 프로필 수정, 초대 코드 인증, 기수 보드는 마이 스택에서 push한다. 코드 인증 과정의 S10 저장 뒤에는 S09 기수 보드로 이어진다.
- 공연 상세, 정렬, 로그인 안내, 페스티벌 전환처럼 시안에서 시트가 열린 상태를 그린 화면은 앱에서도 시트 정책을 적용한다.
