#!/usr/bin/env bash
set -euo pipefail
export XDG_DATA_HOME="$(mktemp -d)"
export NOMAD_TEST=1
trap 'rm -rf "$XDG_DATA_HOME"' EXIT
run() {
    local log
    log=$(mktemp "$XDG_DATA_HOME/log.XXXXXX")
    timeout "${TEST_TIMEOUT:-60}" godot --headless "$@" 2>&1 | tee "$log" || return 1
    if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL:|ObjectDB instances were leaked' "$log"; then return 1; fi
}
run --editor --quit
for test in tests/test_*.gd; do run --script "$test"; done
run --quit-after 60 -- --smoke
run tests/world.tscn
run tests/frontier.tscn
run tests/steppe.tscn
run tests/realism.tscn
run tests/controls.tscn
run --fixed-fps 60 tests/climb.tscn
run --fixed-fps 60 tests/offroad.tscn
run tests/phone.tscn
run tests/maintenance.tscn
run tests/journey.tscn
run tests/ikhtamir.tscn
TEST_TIMEOUT=180 run --fixed-fps 60 tests/drive_trip.tscn
run --fixed-fps 60 tests/soum_drive.tscn
run --fixed-fps 60 tests/bridge.tscn
run --fixed-fps 60 tests/motion.tscn
run tests/convoy.tscn -- host &
server=$!
sleep 1
run tests/convoy.tscn -- client
wait "$server"
