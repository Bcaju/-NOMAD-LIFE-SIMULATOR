set -euo pipefail
unset NOMAD_DATABASE_URL GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET GOOGLE_REDIRECT_URI
if [[ -n "${NOMAD_TEST_DATABASE_URL:-}" ]]; then export NOMAD_DATABASE_URL="$NOMAD_TEST_DATABASE_URL"; fi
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
timeout 40 python3 tests/identity_restart.py
