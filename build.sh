#!/bin/sh
# Build the browser page. Does not download a toolchain (D-016).
# Needs AdaWebPack 24 at $ADAWEBPACK (default ~/toolchains/adawebpack-24)
# and wasm-ld on PATH. Native tests do not need this script.
set -e
cd "$(dirname "$0")"
A=${ADAWEBPACK:-$HOME/toolchains/adawebpack-24}
if [ ! -x "$A/usr/bin/llvm-gcc" ]; then
  echo "AdaWebPack is not installed at $A"
  echo "Run tools/get-toolchain.sh after you agree to the download (D-016)."
  exit 1
fi
LD=$(command -v wasm-ld || true)
if [ -z "$LD" ]; then
  echo "wasm-ld not found (install the lld package)"
  exit 1
fi
export LD_LIBRARY_PATH="$A/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
rm -rf obj/wasm
mkdir -p obj/wasm web
cd obj/wasm
for F in \
  ../../src/pocket_mind-rng.adb \
  ../../src/pocket_mind-bytes.adb \
  ../../src/pocket_mind-crc.adb \
  ../../src/pocket_mind-net.adb \
  ../../src/pocket_mind-memory.adb \
  ../../src/pocket_mind-nlse.adb \
  ../../src/pocket_mind-brain.adb \
  ../../src/pocket_api.adb
do
  echo "cc $F"
  "$A/usr/bin/llvm-gcc" -c --target=wasm32 -O2 -gnat2022 -gnatwa -gnatwe -gnatp \
    --RTS="$A/usr/lib/rts-native" -I../../src "$F"
done
python3 - "$A/usr/lib/rts-native/adalib/libgnat.a" libgnat-wasm.a << 'PY'
import os, subprocess, sys
src, dst = sys.argv[1:]
os.makedirs("rts-pick", exist_ok=True)
members = subprocess.check_output(["ar", "t", src], text=True).split()
keep = []
for i, member in enumerate(members):
    data = subprocess.check_output(["ar", "p", src, member])
    if data.startswith(b"\0asm") or data.startswith(b"BC\xc0\xde"):
        path = os.path.join("rts-pick", f"{i:04d}-{member}")
        open(path, "wb").write(data)
        keep.append(path)
if not keep:
    sys.exit("no wasm objects in libgnat.a")
subprocess.check_call(["ar", "rcs", dst, *keep])
print(f"rts archive {len(keep)} wasm members")
PY
EXPORTS="pm_init pm_ready pm_text_ptr pm_text_cap pm_observe pm_note pm_train \
pm_consolidate pm_generate pm_query pm_judge pm_write_nlse pm_nlse_ptr \
pm_nlse_len pm_nlse_at pm_nlse_check pm_write_gloss pm_gloss_ptr pm_gloss_len \
pm_state_ptr pm_state_bytes pm_export_state pm_import_state pm_hash \
pm_memory_score pm_memory_text pm_mark"
set --
for E in $EXPORTS; do
  set -- "$@" "--export=$E"
done
"$LD" --no-entry --export-memory --allow-undefined --strip-all \
  "$@" \
  -z stack-size=1048576 --initial-memory=16777216 \
  -o pocket.wasm \
  ./*.o \
  libgnat-wasm.a
cp pocket.wasm ../../web/pocket.wasm
cd ../..
python3 tools/embed.py web/pocket.wasm web/template.html index.html version.txt
echo "Built index.html and web/pocket.wasm ($(wc -c < web/pocket.wasm) bytes)"
