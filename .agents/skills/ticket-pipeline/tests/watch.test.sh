#!/bin/bash
d=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d)
cat > "$t/rex" <<'R'
#!/bin/bash
if [[ "$1" == block ]]; then cat "$FAKE/$4" 2>/dev/null || exit 3; exit; fi
exec 9>>"$FAKE/started"; bash "$FAKE/events"
R
chmod +x "$t/rex"
export FAKE="$t" PATH="$t:$PATH"
fails=0
status() { echo "{\"records\":[{\"state\":\"$2\",\"app\":\"pi\"}${3:+,{\"id\":\"context\",\"state\":\"blocked\",\"msg\":\"$3\"\}}]}" > "$t/$1"; }
check() {
  local name="$1" want="$2" max="$3" start=$SECONDS got; shift 3
  got=$(bash "$d/watch.sh" -t 3 -s "$t/seen" "$@")
  if [[ "$got" == "$want" && $((SECONDS - start)) -le $max ]]; then echo "ok   $name"; else echo "FAIL $name: [$got] ($((SECONDS - start))s)"; fails=1; fi
}
echo 'exec sleep 9' > "$t/events"
status a idle; status b working
check "reports a pane that already stopped" "STOPPED a idle" 1 a b
status a working
check "times out while all work" "STILL WORKING" 4 a b
check "reports a closed pane" "GONE zz" 1 a zz
status b working "compacted 1 151000"
check "reports a compaction" "CONTEXT b compacted 1 151000" 1 a b
check "reports the same alert only once" "STILL WORKING" 4 a b
status b working "compacted 2 152000"
check "reports the second compaction" "CONTEXT b compacted 2 152000" 1 a b
status a idle; status b working "compacted 3 153000"
check "reports two changes together" "STOPPED a idle
CONTEXT b compacted 3 153000" 1 a b
status a working; status b working
cat > "$t/events" <<X
sleep 1; echo '{"records":[{"state":"done"}]}' > "$t/b"
echo '{"block_id":"b","name":"program_status_changed"}'; exec sleep 9
X
check "wakes on the event" "STOPPED b done" 2 a b
exit $fails
