# Git과 PR 작업

## 작업 시작

- 모든 작업은 GitHub 이슈에서 시작한다.
- 기존 파일과 모듈 의존성을 먼저 확인한 뒤 수정한다. 다른 작업자의 미커밋 변경은 보존한다.
- 변경 범위를 좁게 유지하고 기능별 커밋으로 분리한다.
- 10분 동안 의미 있는 편집이 없으면 현재 진행 상황과 다음 접근을 사용자에게 알린다.

## 브랜치와 커밋

- `feature/<작업명>` 브랜치에서 작업하며 PR 대상은 `develop`이다.
- 운영 배포·심사 제출은 고정 `release` 브랜치로 한다(Attendance_iOS와 같은 방식). `release/X.Y.Z` 브랜치는 더 만들지 않는다.
  1. 배포할 버전을 develop에서 먼저 올린다. `Config/Prod.xcconfig` · `Config/Stage.xcconfig`의 `FESTICORE_VERSION`과 `Project+Environment.swift`의 `appVersion`을 같은 값으로 바꾸는 feature PR을 develop에 머지한다.
  2. `develop` → `release` PR을 만든다(`gh pr create --base release --head develop`). 담당자는 `Roy-wonji`로 지정한다.
  3. 이 PR은 **일반 머지(merge commit)** 한다. `gh pr merge <PR> --merge --subject "<PR 제목> (#PR번호)" --body ""`. `--delete-branch`는 쓰지 않는다(develop이 지워진다).
  4. release push가 iOS Deploy를 시작한다. 앱 설정에서 버전을 읽어 TestFlight 업로드 → 자동 심사 제출 → 숫자 버전 태그 → GitHub Release를 만든다.
- `release`는 보호 브랜치다. 직접 커밋 · 푸시 · 삭제하지 않고 develop에서 오는 PR로만 바꾼다(훅이 막는다).
- 버전을 올리지 않고 release에 머지하면 같은 버전의 재업로드로 처리돼 심사 후보와 버전 태그가 새 커밋으로 바뀐다. 의도한 재업로드가 아니면 버전부터 올린다.
- 브랜치 이름에 이슈 번호를 넣지 않는다. 각 커밋 제목 끝에는 해당 작업 이슈 번호를 `#27`처럼 붙인다.
- 커밋 제목과 본문을 한국어로 작성한다. Tuist 기반, Core, UI, 문서 등 독립적인 변경은 나누어 커밋한다.
- 다른 작업자의 수정이 섞여 있을 수 있으므로 `git status`와 `git diff`를 확인하고 소유 파일만 stage한다.
- PR 줄 수 제한은 두지 않는다. 함께 검증할 큰 묶음은 2,000줄을 넘어도 한 PR로 올리고 억지로 쪼개지 않는다. 검증이 끝난 PR은 squash merge한다.

## 스쿼시 머지 메시지

CIRQLE-Native-Mobile과 같은 방식이다.

- 머지는 squash merge만 쓴다. 스쿼시 커밋은 **제목 한 줄만** 남기고 본문은 비운다. 예외는 `develop` → `release` 배포 PR 하나다. 이 PR을 스쿼시하면 release에만 있는 커밋이 생겨 다음 배포 때 버전 줄이 충돌하므로 일반 머지하고, 커밋 제목은 같은 규칙(제목 한 줄, 본문 없음)을 따른다.
- 제목은 PR 제목에 ` (#PR번호)`를 붙인 것이다. PR 제목을 한국어로 쓰고 끝에 작업 이슈 번호를 붙여 두면 그대로 커밋 제목이 된다. (예: `온보딩 페이지 점을 한 화면에 고정하고 온보딩 뒤 로그인으로 바로 잇는다 #629 (#632)`)
- 작업 내용 · 검증 · 변경 요약은 PR 본문에만 남기고 커밋 기록에는 넣지 않는다.
- 머지 후 원격 브랜치와 로컬 브랜치를 모두 지운다. 단 `develop` → `release` PR에서는 어느 쪽도 지우지 않는다.

```bash
gh pr checks <PR 번호> --watch      # CI가 모두 통과할 때까지 기다린다
gh pr merge <PR 번호> --squash --delete-branch --subject '<PR 제목> (#<PR 번호>)' --body ""
git switch develop && git pull --ff-only
git fetch --prune
test "$(gh pr view <PR 번호> --json state -q .state)" = MERGED && git branch -D feature/<작업명>
```

- 스쿼시 머지는 기록이 달라 `git branch -d`가 "병합 안 됨"으로 거부한다. PR이 `MERGED`인지 확인하고 `-D`로 지운다. 작업 트리를 썼다면 `git worktree remove`로 함께 지운다.
- 머지 후 `gh pr view <PR 번호> --json mergeCommit -q .mergeCommit.oid`로 머지 커밋을 찾고, `gh api repos/FESTICORE/FestiCore-iOS/commits/<OID> --jq '.commit.message'`로 제목 한 줄만 남았는지 확인한다. 메시지 수정을 위해 `develop` 이력을 다시 쓰지 않는다.
- 저장소 설정으로도 강제한다(관리자 변경): 스쿼시 전용, 제목 `PR_TITLE`, 본문 `BLANK`. 확인 명령:
  `gh api repos/FESTICORE/FestiCore-iOS --jq '.allow_merge_commit, .allow_rebase_merge, .squash_merge_commit_title, .squash_merge_commit_message'` → `false` · `false` · `PR_TITLE` · `BLANK`

## PR 검증

PR을 생성할 때 `gh pr create --assignee Roy-wonji`로 작성자를 담당자로 지정한다. 다른 방법으로 PR을 만들었다면 `gh pr edit <PR 번호> --add-assignee Roy-wonji`를 실행한다. 생성 직후 `gh pr view <PR 번호> --json assignees`로 할당 여부를 확인한다. `.github/workflows/assign-pr-owner.yml`도 생성·재개·담당자 해제·새 커밋 시 누락된 할당을 복구한다.

PR 본문에는 변경 범위, 테스트 명령과 결과, 실행하지 못한 검증을 구분해 쓴다. PR 라벨은 저장소에 있는 작업 유형 라벨을 사용한다. CI 성공과 로컬 테스트, 실기기 검증을 같은 결과로 표현하지 않는다. 이슈는 작업 PR이 합쳐지고 요구 사항을 확인한 뒤 닫는다.

AI 리뷰가 요청되면 결과가 도착했는지 확인한다. 리뷰 요청만으로 승인이나 완료를 추정하지 않는다.
외부 리뷰 API의 일일 할당량 초과로 작업이 경고와 함께 끝나면 해당 HEAD의 리뷰는 미완료로 기록한다. CI 작업 성공 표시만으로 AI 리뷰 완료를 주장하지 않는다.
