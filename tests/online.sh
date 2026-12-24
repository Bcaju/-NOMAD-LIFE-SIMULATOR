set -euo pipefail
export NOMAD_DB=:memory:
export PORT=18765
python3 server/rooms.py &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; if [[ -n "${scratch:-}" ]]; then rm -rf "$scratch"; fi' EXIT
sleep 1
kill -0 "$pid"
scratch=$(mktemp -d)
export XDG_DATA_HOME="$scratch"
timeout 35 godot --headless tests/frontier.tscn 2>&1 | tee "$XDG_DATA_HOME/result"
if grep -q "ERROR:" "$XDG_DATA_HOME/result"; then exit 1; fi
python3 tests/rooms.py
