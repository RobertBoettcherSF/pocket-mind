#!/bin/sh
# Builds ada-loop and checks that it only runs gprbuild inside the folder.
set -u
cd "$(dirname "$0")/.." || exit 1
fail=0
say() { printf '%s\n' "$*"; }

gm=""
if command -v gnatmake-12 >/dev/null 2>&1; then
  gm=$(command -v gnatmake-12)
elif command -v gnatmake >/dev/null 2>&1; then
  gm=$(command -v gnatmake)
fi
if [ -z "$gm" ]; then
  say "ada-loop FAIL no gnatmake"
  exit 1
fi
if ! command -v gprbuild >/dev/null 2>&1; then
  say "ada-loop FAIL no gprbuild"
  exit 1
fi

mkdir -p bin obj
log=$(mktemp)
"$gm" -gnata -gnatwa -gnatwe -O1 -o bin/ada-loop src/ada_loop.adb >"$log" 2>&1
if [ $? -ne 0 ] || grep -q -i 'warning:' "$log"; then
  cat "$log"
  say "ada-loop FAIL compile"
  exit 1
fi

dir=$(mktemp -d)
corpus=$(mktemp -d)
mkdir -p "$corpus/verified/keep_range" "$corpus/verified/hello_skip"
cat >"$corpus/verified/keep_range/range_demo.adb" << 'EOF'
procedure Range_Demo is
   type Small is range 1 .. 3;
begin
   null;
end Range_Demo;
EOF
cat >"$corpus/verified/keep_range/ex.gpr" << 'EOF'
project Ex is
   for Main use ("range_demo.adb");
end Ex;
EOF
cat >"$corpus/verified/hello_skip/hello.adb" << 'EOF'
procedure Hello is
begin
   null;
end Hello;
EOF
cat >"$corpus/verified/hello_skip/ex.gpr" << 'EOF'
project Ex is
   for Main use ("hello.adb");
end Ex;
EOF
port=8766
POCKET_ADA_CORPUS="$corpus" bin/ada-loop "$dir" "$port" >obj/ada-loop.log 2>&1 &
pid=$!
cleanup() {
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  rm -rf "$dir" "$corpus"
}
trap cleanup EXIT

ready=0
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
  if curl -sf "http://127.0.0.1:$port/status" | grep -q 'gprbuild: yes'; then
    ready=1
    break
  fi
  sleep 0.1
done
if [ "$ready" -ne 1 ]; then
  cat obj/ada-loop.log
  say "ada-loop FAIL status"
  exit 1
fi
grep -q 'No request from the page yet' "$dir/GOAL.txt" || { say "ada-loop FAIL startup goal"; exit 1; }
grep -q 'started' "$dir/PROGRESS.txt" || { say "ada-loop FAIL startup progress"; exit 1; }
grep -q 'connected' "$dir/PROGRESS.txt" || { say "ada-loop FAIL page progress"; exit 1; }
grep -q 'page is connected' "$dir/OBSTACLES.txt" || { say "ada-loop FAIL startup obstacles"; exit 1; }
grep -q 'page asked for status' obj/ada-loop.log || { say "ada-loop FAIL terminal status"; exit 1; }
grep -q 'examples 1' obj/ada-loop.log || { cat obj/ada-loop.log; say "ada-loop FAIL example count"; exit 1; }
examples=$(curl -sf "http://127.0.0.1:$port/examples")
printf '%s\n' "$examples" | grep -q 'Range_Demo' || { printf '%s\n' "$examples"; say "ada-loop FAIL example body"; exit 1; }
printf '%s\n' "$examples" | grep -q 'procedure Hello' && { say "ada-loop FAIL served hello"; exit 1; }
printf '%s\n' "$examples" | grep -q 'count: 1' || { say "ada-loop FAIL example count body"; exit 1; }

note=$(python3 - "$port" << 'PY'
import sys, urllib.request
port = sys.argv[1]
body = b"POCKET-CHECK 1\ngoal: the chat asked for Ada\nnote: skipped: no file named .adb and no file named .gpr. Saw: program HelloGPR;\nend\n"
req = urllib.request.Request(
    f"http://127.0.0.1:{port}/check",
    data=body,
    method="POST",
    headers={"Content-Type": "text/plain"},
)
with urllib.request.urlopen(req) as res:
    sys.stdout.write(res.read().decode())
PY
)
printf '%s\n' "$note" | grep -q 'status: skipped' || { printf '%s\n' "$note"; say "ada-loop FAIL skip"; exit 1; }
grep -q 'program HelloGPR;' "$dir/OBSTACLES.txt" || { say "ada-loop FAIL skip obstacles"; exit 1; }
grep -q 'skipped' "$dir/PROGRESS.txt" || { say "ada-loop FAIL skip progress"; exit 1; }
if [ -f "$dir/hello.adb" ]; then
  say "ada-loop FAIL skip wrote a source file"
  exit 1
fi
grep -q 'skipped' obj/ada-loop.log || { say "ada-loop FAIL terminal skip"; exit 1; }

headers=$(curl -s -D - -o /dev/null -X OPTIONS "http://127.0.0.1:$port/check" \
  -H 'Origin: https://rawcdn.githack.com' \
  -H 'Access-Control-Request-Method: POST' \
  -H 'Access-Control-Request-Private-Network: true')
printf '%s\n' "$headers" | grep -q 'Access-Control-Allow-Private-Network: true' || {
  say "ada-loop FAIL cors"
  exit 1
}

post() {
  python3 - "$1" "$2" "$3" "$port" << 'PY'
import pathlib, sys, urllib.request
adb, gpr, goal, port = sys.argv[1:]
adb_b = pathlib.Path(adb).read_bytes()
gpr_b = pathlib.Path(gpr).read_bytes()
if not adb_b.endswith(b"\n"):
    adb_b += b"\n"
if not gpr_b.endswith(b"\n"):
    gpr_b += b"\n"
body = ("POCKET-CHECK 1\ngoal: " + goal + "\n").encode()
body += f"file hello.adb {len(adb_b)}\n".encode() + adb_b + b"\n"
body += f"file hello.gpr {len(gpr_b)}\n".encode() + gpr_b + b"\n"
body += b"end\n"
req = urllib.request.Request(
    f"http://127.0.0.1:{port}/check",
    data=body,
    method="POST",
    headers={"Content-Type": "text/plain"},
)
try:
    with urllib.request.urlopen(req) as res:
        sys.stdout.write(res.read().decode())
except urllib.error.HTTPError as err:
    sys.stdout.write(err.read().decode())
    sys.exit(0)
PY
}

evil=$(post tests/fixtures/good-hello.adb tests/fixtures/evil-hello.gpr "refuse a driver change")
printf '%s\n' "$evil" | grep -q 'status: refused' || { printf '%s\n' "$evil"; say "ada-loop FAIL refuse"; exit 1; }
if [ -f "$dir/build/gprbuild.txt" ]; then
  say "ada-loop FAIL gprbuild ran on a refused project"
  exit 1
fi
grep -q 'refused' "$dir/OBSTACLES.txt" || { say "ada-loop FAIL obstacles"; exit 1; }
grep -q 'refuse a driver change' "$dir/GOAL.txt" || { say "ada-loop FAIL goal"; exit 1; }

bad=$(post tests/fixtures/bad-hello.adb tests/fixtures/bad-hello.gpr "a body that should not compile")
printf '%s\n' "$bad" | grep -q 'status: fail' || { printf '%s\n' "$bad"; say "ada-loop FAIL bad build"; exit 1; }
printf '%s\n' "$bad" | grep -q 'nul' || { printf '%s\n' "$bad"; say "ada-loop FAIL bad output"; exit 1; }
grep -q 'fail' "$dir/PROGRESS.txt" || { say "ada-loop FAIL progress"; exit 1; }
test -f "$dir/hello.adb" || { say "ada-loop FAIL source"; exit 1; }

good=$(post tests/fixtures/good-hello.adb tests/fixtures/good-hello.gpr "a body that should compile")
printf '%s\n' "$good" | grep -q 'status: ok' || { printf '%s\n' "$good"; say "ada-loop FAIL good build"; exit 1; }
grep -q '^none' "$dir/OBSTACLES.txt" || { say "ada-loop FAIL clear obstacles"; exit 1; }

python3 - "$port" << 'PY'
import sys, urllib.request
port = sys.argv[1]
body = b"POCKET-CHECK 1\ngoal: escape\nfile ../hello.adb 8\nnot ada\n\nend\n"
req = urllib.request.Request(
    f"http://127.0.0.1:{port}/check",
    data=body,
    method="POST",
    headers={"Content-Type": "text/plain"},
)
try:
    with urllib.request.urlopen(req) as res:
        text = res.read().decode()
        code = res.status
except urllib.error.HTTPError as err:
    text = err.read().decode()
    code = err.code
if code == 200 and "status: ok" in text:
    sys.exit("path escaped")
if "bad filename" not in text and "status: refused" not in text:
    sys.exit("unexpected " + text)
PY

say "ada-loop ok"
exit 0
