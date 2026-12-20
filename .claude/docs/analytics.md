# 분석 (Sentry · Mixpanel)

Sentry·Mixpanel 코드(초기화·이벤트·화면 추적·성능 추적·오류 보고)는 `Projects/Service/FestiCoreAnalytics`에 두고, Picke-iOS(`SWYP-Find/Picke-iOS`) `Projects/Service/PickeAnalytics/Sources`의 아래 파일과 같은 구조·호출 방식으로 쓴다.

| Picke | 역할 |
| --- | --- |
| `Configuration/SentryConfiguration` · `MixpanelConfiguration` | 초기화 설정 |
| `UseCase/AnalyticsUseCase+Live` | `AnalyticsUseCase` 라이브 등록 |
| `Trace/PickeTracedView` | 화면 · 성능 추적 |

- 다른 모듈은 `FestiCoreAnalytics`의 `AnalyticsUseCase`를 주입받는다([의존성 주입](dependency-injection.md)).
- Sentry · Mixpanel을 다른 모듈에서 import하지 않는다. `.claude/scripts/check-boundaries`가 검사한다.

## 서버 운영 지표 (FestiCoreMetrics)

어드민 '축제별 운영 지표'용 이벤트는 Sentry·Mixpanel과 별개로 `Projects/Service/FestiCoreMetrics`가 `POST /api/v1/metrics/events`로 보낸다. 사용자 식별 없이 `X-Device-Id`(기기 등록 UUID)만 쓰므로 분석 수집 동의와 무관하다.

- 호출부는 `@Dependency(\.metricsRecorder)`의 `record(MetricEvent)`만 부른다. 테스트·프리뷰 기본값은 아무것도 하지 않는 기록기다.
- 메모리 버퍼에 모아 20건·30초·백그라운드 진입 중 먼저 오는 때 보낸다. 자동 전송은 2.5초 이상 간격을 둬 분당 30회 제한을 넘지 않는다. 5xx·네트워크 실패는 버퍼(최대 100건, 오래된 것부터 버림)에 되돌리고 400·404는 배치를 버린다.
- 서버는 이벤트 한 건이라도 어긋나면 배치 전체를 400으로 거절한다. `MetricEventBody`가 festivalId 형식, props 키·값, 이름별 필수 필드를 보내기 전에 검사해 어긋난 이벤트를 버린다. props에 토큰·개인 정보를 넣지 않는다.
- 기록 위치: `app.cold_start`(App `ColdStartMetric`), `live.poll`(`NetworkFestivalLiveBoardService`), `status.update`(`BearerBoardFeature`), `offline.open`(`FestivalFeature`·`FestivalFlagDetailFeature`), `screen.open`(`AnalyticsUseCase+Live`의 screenView), `push.received`(`AppDelegate+Push`), `pack.download`(`NetworkPackSyncService`).
