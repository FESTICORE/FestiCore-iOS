#!/usr/bin/env bash

set -euo pipefail

readonly destination="${SIMULATOR_DESTINATION:?SIMULATOR_DESTINATION is required}"
readonly simulator_udid="${destination##*,id=}"

if [[ -z "$simulator_udid" || "$simulator_udid" == "$destination" ]]; then
  echo "시뮬레이터 destination에서 UDID를 찾을 수 없습니다: $destination" >&2
  exit 1
fi

simulator_state="$(xcrun simctl list devices available -j | python3 -c '
import json
import sys

devices = json.load(sys.stdin)["devices"]
print(next((device["state"] for runtime in devices.values() for device in runtime if device.get("udid") == sys.argv[1]), ""))
' "$simulator_udid")"

case "$simulator_state" in
  Booted)
    ;;
  Shutdown)
    # 러너의 프로세스 수가 한도에 가까우면 "insufficient system resources"로 부팅이 거부된다.
    # 그때는 대상 외에 켜진 시뮬레이터를 끄고 한 번만 다시 켠다.
    if ! boot_output="$(xcrun simctl boot "$simulator_udid" 2>&1)"; then
      echo "$boot_output" >&2
      if [[ "$boot_output" != *"insufficient system resources"* ]]; then
        exit 1
      fi
      xcrun simctl list devices booted -j | python3 -c '
import json
import sys

devices = json.load(sys.stdin)["devices"]
print("\n".join(device["udid"] for runtime in devices.values() for device in runtime if device.get("udid") != sys.argv[1]))
' "$simulator_udid" | while read -r other_udid; do
        [[ -n "$other_udid" ]] || continue
        echo "자원 확보를 위해 다른 시뮬레이터를 끕니다: $other_udid"
        xcrun simctl shutdown "$other_udid" || true
      done
      xcrun simctl boot "$simulator_udid"
    fi
    if [[ -n "${GITHUB_ENV:-}" ]]; then
      echo "SIMULATOR_BOOTED_BY_JOB=$simulator_udid" >> "$GITHUB_ENV"
    fi
    ;;
  *)
    echo "iPhone Duo 상태를 확인할 수 없습니다: $simulator_udid ($simulator_state)" >&2
    exit 1
    ;;
esac
xcrun simctl bootstatus "$simulator_udid" -b
xcrun simctl spawn "$simulator_udid" /usr/bin/true

echo "CI 시뮬레이터 준비 완료: $simulator_udid"
