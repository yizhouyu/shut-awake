#!/bin/zsh
# End-to-end dry run of "Dark screen for agents" with the real app binary and a FAKE lock: nothing turns
# black, no virtual display, no display sleep, the screen is never locked. Needs Input Monitoring for the
# terminal that runs it (the listener is real). Prints PASS/FAIL per scenario.
#   sh scripts/agent-dry-run.sh            (builds first)
set -u
cd "$(dirname "$0")/.."
swift build -q || exit 1
BIN=$(swift build --show-bin-path)/ShutAwake
T=$(mktemp -d /tmp/shutawake-dry.XXXXXX)
swiftc -O scripts/post-synthetic-moves.swift -o "$T/poster" || exit 1
fails=0
check() { # name, file, must-contain regex..., then "--" and must-not-contain regex...
  local name=$1 f=$2; shift 2; local ok=1 mode=yes
  for p in "$@"; do
    if [[ $p == -- ]]; then mode=no; continue; fi
    if [[ $mode == yes ]] && ! grep -qE "$p" "$f"; then ok=0; echo "    missing: $p"; fi
    if [[ $mode == no ]] && grep -qE "$p" "$f"; then ok=0; echo "    unexpected: $p"; fi
  done
  if (( ok )); then echo "PASS  $name"; else echo "FAIL  $name"; fails=$((fails+1)); sed 's/^/    | /' "$f"; fi
}
order() { # file, regex A, regex B: the first A comes before the first B
  local a b; a=$(grep -nE "$2" "$1" | head -1 | cut -d: -f1); b=$(grep -nE "$3" "$1" | head -1 | cut -d: -f1)
  [[ -n $a && -n $b && $a -lt $b ]]
}
start() { "$BIN" --agent-dry-run "$@" > "$T/out" 2>/dev/null & P=$!; }
finish() { local i; for i in {1..50}; do kill -0 $P 2>/dev/null || return 0; sleep 0.1; done; }   # wait until it exits
until_active() { local i; for i in {1..100}; do grep -q '"phase":"active"' "$T/out" && return 0; sleep 0.2; done; return 1; }
# The "user is active" assertion the mode holds (the dry run declares a remote user: no display wake).
ua() { pmset -g assertions | grep -c 'ShutAwake (dry run): Dark screen for agents' | tr -d ' '; }
ua_check() { if [[ $2 == $3 ]]; then echo "PASS  ... $1 (UserIsActive assertions: $2)"; else echo "FAIL  ... $1 (UserIsActive assertions: $2, expected $3)"; fails=$((fails+1)); fi; }
ok_order() { if order "$T/out" "$2" "$3"; then echo "PASS  ... $1"; else echo "FAIL  ... $1"; fails=$((fails+1)); fi; }
LID=$(ioreg -r -k AppleClamshellState -d 1 | grep -q '"AppleClamshellState" = Yes' && echo closed || echo open)
echo "(lid is $LID)"

# 1. Self-check: no real input seen → refuses, nothing built.
start --agent-dry-ignore-real; sleep 2; kill -TERM $P; finish
check "self-check refuses without real input" "$T/out" 'refused\(.*noHumanInputSeen' -- 'createVirtualDisplay' 'blackOut'

# 2. Synthetic input while dark never locks; quitting then locks first.
start --agent-dry-assume-human --agent-dry-ignore-real; until_active; UA_ON=$(ua); "$T/poster" $P >/dev/null & PP=$!; wait $PP; sleep 1.5; kill -TERM $P; finish; UA_OFF=$(ua)
# The listener must see the poster's events (they pass the HID tap) and mark every one "not a person".
check "synthetic input does not lock; quit locks first" "$T/out" '"phase":"active"' "\"pid\":$PP,\"human\":false" 'lock\(.*appQuitting' '"restore"' 'exit' -- 'humanInput' "\"pid\":$PP,\"human\":true"
echo "      (poster events seen by the listener: $(grep -c "\"pid\":$PP," "$T/out"), none counted as a person)"
ok_order "lock before restore" 'lock\(' '"restore"'
ua_check "user activity held while dark" $UA_ON 1
ua_check "released after lock and restore" $UA_OFF 0

# 3. Black screen fails → lock, then restore (needs the lid open: with it closed nothing is made black).
if [[ $LID == open ]]; then
  start --agent-dry-assume-human --agent-dry-ignore-real --agent-dry-fail-blackout; until_active; sleep 1; kill -TERM $P; finish
  check "blackout failure locks then restores" "$T/out" 'lock\(.*blackoutFailed' 'lockedAndRestored\(.*blackoutFailed'
  ok_order "lock before restore" 'lock\(' '"restore"'
else echo "SKIP  blackout failure (lid closed)"; fi

# 4. Lock never confirmed → display off, tell the owner, keep black (no restore); quitting then hands the
#    black screen to the watchdog, which locks (its fake lock works) and only then restores.
start --agent-dry-assume-human --agent-dry-ignore-real --agent-dry-fail-lock; until_active; kill -USR1 $P; sleep 0.5; UA_LOCKING=$(ua); sleep 3.5; finish; sleep 1
check "lock failure: display off, stays black, watchdog takes over" "$T/out" 'displaySleep' 'lockFailed' '"notify":true' 'watchdog_locked_and_restored' -- '"restore"'
ua_check "released as soon as it starts locking" $UA_LOCKING 0
ua_check "none left after the watchdog takes over" $(ua) 0

# 5. Quit while still arming → lock first.
start --agent-dry-assume-human --agent-dry-ignore-real; sleep 3; kill -TERM $P; finish
check "quit while arming locks first" "$T/out" 'createVirtualDisplay' 'lock\(.*appQuitting' '"restore"' -- '"phase":"active"'
ok_order "lock before restore" 'lock\(' '"restore"'

# 6. Crash while dark → the crash handler locks.
start --agent-dry-assume-human --agent-dry-ignore-real --agent-dry-crash-after 13; until_active; sleep 3; finish
check "crash locks" "$T/out" '"phase":"active"' 'crash_locked'

# 7. kill -9 while dark → the watchdog locks and restores.
start --agent-dry-assume-human --agent-dry-ignore-real; until_active; kill -KILL $P; sleep 2
check "kill -9: watchdog locks and restores" "$T/out" '"phase":"active"' 'watchdog_locked_and_restored'

# 8. App hangs (SIGSTOP) → no heartbeats → the watchdog locks.
start --agent-dry-assume-human --agent-dry-ignore-real; until_active; kill -STOP $P; sleep 6.5; kill -CONT $P; kill -TERM $P; finish
check "hang: watchdog locks" "$T/out" 'watchdog_hang_locked' '"restore"'

# 9. `killall ShutAwake` also sends SIGTERM to the watchdog: it must ignore it and stay on guard.
start --agent-dry-assume-human --agent-dry-ignore-real; until_active
W=$(pgrep -f "$BIN --agent-watchdog $P" | head -1); [[ -n $W ]] && kill -TERM $W; sleep 0.5
if [[ -n $W ]] && kill -0 $W 2>/dev/null; then echo "PASS  watchdog ignores SIGTERM"; else echo "FAIL  watchdog ignores SIGTERM ($W)"; fails=$((fails+1)); fi
kill -TERM $P; finish; sleep 0.5
if [[ -n $W ]] && ! kill -0 $W 2>/dev/null; then echo "PASS  ... and exits after a clean finish"; else echo "FAIL  ... watchdog still running"; fails=$((fails+1)); fi

# 10. SIGHUP / SIGINT quit through the normal path → lock first.
start --agent-dry-assume-human --agent-dry-ignore-real; until_active; kill -HUP $P; finish
check "SIGHUP locks first" "$T/out" 'lock\(.*appQuitting' '"restore"' 'exit' -- 'watchdog_locked'
ok_order "lock before restore" 'lock\(' '"restore"'

# 11. Another display connected → refuses.
start --agent-dry-assume-human --agent-dry-other-display; sleep 1.5; kill -TERM $P; finish
check "other display refuses" "$T/out" 'refused\(.*otherDisplay' -- 'createVirtualDisplay'

# 12. Launched like a normal app (through LaunchServices, not a shell): kill -9 → the watchdog still takes over.
#     Uses the built app bundle; --agent-dry-no-tap because that app has no Input Monitoring of its own.
APP=build/ShutAwake.app
if [[ -d $APP ]]; then
  rm -f "$T/open"; open -n "$APP" --stdout "$T/open" --stderr /dev/null --args --agent-dry-run --agent-dry-assume-human --agent-dry-ignore-real --agent-dry-no-tap
  for i in {1..80}; do grep -q '"phase":"active"' "$T/open" 2>/dev/null && break; sleep 0.2; done
  OP=$(pgrep -f "$PWD/$APP/Contents/MacOS/ShutAwake --agent-dry-run" | head -1)
  [[ -n $OP ]] && kill -KILL $OP; sleep 2
  check "opened as an app, kill -9: watchdog takes over" "$T/open" '"phase":"active"' 'watchdog_locked_and_restored'
  left2=$(pgrep -f "$PWD/$APP/Contents/MacOS/ShutAwake --agent-" || true); [[ -n $left2 ]] && { echo "FAIL  leftover: $left2"; fails=$((fails+1)); kill $left2 2>/dev/null; }
else echo "SKIP  opened as an app (run scripts/build.sh first)"; fi

left=$(pgrep -f "$BIN --agent-" || true)
if [[ -n $left ]]; then echo "FAIL  leftover processes: $left"; fails=$((fails+1)); kill $left 2>/dev/null; else echo "PASS  no leftover processes"; fi
rm -rf "$T"
echo "$fails failed"
exit $(( fails > 0 ))
