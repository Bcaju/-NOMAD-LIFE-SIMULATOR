# NOMAD accounts

Run one room process. Rooms, active sessions, voice and pending handoffs live in memory.
The existing SQLite default remains for local testing. Use a dedicated backed-up PostgreSQL
database before inviting players. Put its private connection string in Render as
`NOMAD_DATABASE_URL` (use TLS for remote connections). The server creates tables on
startup. Do not point tests at that database. For a disposable test database only,
set `NOMAD_TEST_DATABASE_URL` before running `bash tests/online.sh`.

Switching databases does not copy existing rows. Before switching a service with
player data, stop writes, back up and verify the source, migrate players, trucks,
friends, ranch and google_accounts into an empty target, and verify counts and a
saved career. Do not redeploy over an ephemeral SQLite file that needs preservation.
Keep the original database for rollback. Never commit credentials or player dumps.

## Google

Create a Web application OAuth client, configure its consent screen and register
`https://nomad-life-server.onrender.com/auth/google/callback` exactly.
Configure GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET and GOOGLE_REDIRECT_URI (same URL)
only in Render. Keep request query strings out of logs. Without these settings the
Google route returns 503. Keep the public endpoint behind HTTPS.

In Online choose Google. Verify the six-character label in the game and browser
matches before proceeding, select a Google account, then switch back to the game.
Do not approve unsolicited links. Start within five minutes and return promptly
after sign-in (120 seconds maximum, within the game's five-minute window).
The game keeps its random proof in memory only. Restart login after process
termination or server restart. Leave cancels a pending login. Old clients can
still use the manual one-use code at /auth/google. Guest and Google saves are separate.
A new Google login replaces
the prior Google device token. Guest selects the existing device profile.

Verify /health, real Google login twice with the same account, and cloud load after
a restart before release. Test Android on a disposable emulator using
`bash tests/android_online.sh` after preparing the debug export tools as in CI.
The smoke APK is built from HEAD and never shipped. Check real microphone permission,
background/resume and voice between two physical devices separately.

### Offline copy

Before the first server start, set NOMAD_DATABASE_URL for a new empty target.
Use a consistent SQLite backup made after stopping writes. Run
`python server/migrate.py /private/backup.sqlite` to verify and roll back.
Only after verifying counts run the same command with `--apply`. All five tables
are locked during the copy. Existing rows abort the transaction. Legacy SQLite
backups can omit google_accounts. Keep the source backup private for rollback.
Test with `PYTHONPATH=server python tests/storage_cutover.py` using a separate empty
NOMAD_TEST_DATABASE_URL. The test leaves fixture records in that disposable DB.
