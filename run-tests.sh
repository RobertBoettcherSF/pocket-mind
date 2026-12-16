#!/bin/sh
# One entry point. Native smoke with warnings as errors, then the file checks.
# Prints one summary line per suite and "smoke ok" last.
set -u
cd "$(dirname "$0")" || exit 1
set +e
fail=0

say() { printf '%s\n' "$*"; }

if sh tools/check_docs.sh >/tmp/pocket-docs.txt 2>&1; then
  say "docs ok"
else
  cat /tmp/pocket-docs.txt
  say "docs FAIL"
  fail=1
fi

pick_compiler() {
  if [ -n "${1:-}" ] && [ -x "$1" ]; then
    printf '%s\n' "$1"
    return
  fi
  command -v "$2" 2>/dev/null || true
}

compile_and_run() {
  name=$1
  gm=$2
  dir="obj/native-$name"
  mkdir -p "$dir" bin obj
  log=$(mktemp)
  (
    cd "$dir" && "$gm" -gnat2022 -gnata -gnatwa -gnatwe -O1 \
      -o "$PWD/../../bin/smoke-$name" \
      -I"$PWD/../../src" -I"$PWD/../../tests" \
      "$PWD/../../tests/smoke.adb" \
      -bargs -static
  ) >"$log" 2>&1
  br=$?
  if [ "$br" -ne 0 ] || grep -q -i 'warning:' "$log"; then
    cat "$log"
    say "native $name FAIL"
    fail=1
    return
  fi
  if ldd "bin/smoke-$name" 2>/dev/null | grep -q libgnat; then
    say "native $name FAIL libgnat"
    fail=1
    return
  fi
  "bin/smoke-$name" obj/sample.nlse >"obj/smoke-$name.txt" 2>&1
  br=$?
  if [ "$br" -ne 0 ] || ! grep -q '^smoke ok$' "obj/smoke-$name.txt"; then
    cat "obj/smoke-$name.txt"
    say "native $name FAIL"
    fail=1
    return
  fi
  say "native $name ok"
  cp "obj/smoke-$name.txt" obj/smoke.txt
}

ran=0
if [ -x /workspace/gnat123/bin/gnatmake ]; then
  compile_and_run gnat-12.3 /workspace/gnat123/bin/gnatmake
  ran=1
fi
GM12=$(command -v gnatmake-12 2>/dev/null || true)
if [ -z "$GM12" ]; then
  GM12=$(command -v gnatmake 2>/dev/null || true)
fi
if [ -n "$GM12" ]; then
  compile_and_run gnat12 "$GM12"
  ran=1
fi
GM14=$(command -v gnatmake-14 2>/dev/null || true)
if [ -n "$GM14" ]; then
  compile_and_run gnat14 "$GM14"
else
  say "native gnatmake-14 skipped"
fi
if [ "$ran" -eq 0 ]; then
  say "native FAIL no gnatmake"
  fail=1
fi

if [ -f obj/sample.nlse ]; then
  python3 tests/check_nlse.py obj/sample.nlse >obj/nlse.txt 2>&1
  if [ $? -eq 0 ]; then
    say "nlse ok"
  else
    cat obj/nlse.txt
    say "nlse FAIL"
    fail=1
  fi
  node tests/blocks.mjs >obj/blocks.txt 2>&1
  if [ $? -eq 0 ]; then
    say "blocks ok"
  else
    cat obj/blocks.txt
    say "blocks FAIL"
    fail=1
  fi
  node tests/format.mjs obj/sample.nlse >obj/format.txt 2>&1
  if [ $? -eq 0 ]; then
    say "format ok"
  else
    cat obj/format.txt
    say "format FAIL"
    fail=1
  fi
else
  say "nlse FAIL no sample"
  fail=1
fi

WASM=""
if [ -f web/pocket.wasm ]; then
  WASM=web/pocket.wasm
elif [ -f obj/wasm/pocket.wasm ]; then
  WASM=obj/wasm/pocket.wasm
fi
if [ -n "$WASM" ] && [ -f obj/smoke.txt ]; then
  node tests/wasm_hash.mjs "$WASM" >obj/wasm-hash.txt 2>&1
  wh=$?
  native_hash=$(awk '/^hash /{print $2}' obj/smoke.txt)
  wasm_hash=$(tr -d '[:space:]' <obj/wasm-hash.txt)
  if [ "$wh" -eq 0 ] && [ -n "$native_hash" ] && [ "$native_hash" = "$wasm_hash" ]; then
    say "wasm-hash ok"
  else
    cat obj/wasm-hash.txt
    say "wasm-hash FAIL native=$native_hash wasm=$wasm_hash"
    fail=1
  fi
else
  say "wasm-hash FAIL missing wasm"
  fail=1
fi

if python3 tools/keep_ada_examples.py --self-test >obj/ada-examples.txt 2>&1; then
  say "ada-examples ok"
else
  cat obj/ada-examples.txt
  say "ada-examples FAIL"
  fail=1
fi
if sh tests/ada_loop.sh >obj/ada-loop-test.txt 2>&1; then
  say "ada-loop ok"
else
  cat obj/ada-loop-test.txt
  say "ada-loop FAIL"
  fail=1
fi

if [ "$fail" -eq 0 ]; then
  say "smoke ok"
  exit 0
fi
say "smoke FAIL"
exit 1
