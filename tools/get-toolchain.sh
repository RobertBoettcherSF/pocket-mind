#!/bin/sh
# Opt-in download of the shared AdaWebPack 24 toolchain (D-016).
# Run only after agreeing to the download. build.sh never calls this.
# Installs into $HOME/toolchains/adawebpack-24 and does not copy itself
# into the project tree.
set -e
A=${ADAWEBPACK:-$HOME/toolchains/adawebpack-24}
mkdir -p "$A/lib"
cd "$A"
F=https://archives.fedoraproject.org/pub/archive/fedora/linux/releases/40/Everything/x86_64/os/Packages
for U in \
  https://github.com/godunko/adawebpack/releases/download/24.0.0/adawebpack-24.0.0-git.fc40.x86_64.rpm \
  "$F/l/llvm16-libs-16.0.6-7.fc40.x86_64.rpm" \
  "$F/c/clang16-libs-16.0.6-5.fc40.x86_64.rpm"
do
  echo "Downloading $U"
  curl -fL --retry 3 "$U" | rpm2cpio | cpio -idm --quiet
done
cp usr/lib64/llvm16/lib/libLLVM-16.so usr/lib64/llvm16/lib/libclang-cpp.so.16 lib/
if [ ! -e /usr/lib/x86_64-linux-gnu/libedit.so.0 ]; then
  ln -sf /usr/lib/x86_64-linux-gnu/libedit.so.2 lib/libedit.so.0
fi
if [ ! -e lib/libgnat-14.so ]; then
  SO=$(ldconfig -p | awk '/libgnat-14.so/{print $NF; exit}')
  if [ -n "$SO" ]; then
    cp -a "$SO" lib/libgnat-14.so
  else
    echo "libgnat-14.so is not on this machine."
    echo "llvm-gcc needs it. On Ubuntu, gnat-14 and gnat-12 cannot both be installed."
    echo "Copy libgnat-14.so into $A/lib (the library package is enough)."
    exit 1
  fi
fi
rm -rf usr/lib64
echo "Toolchain ready in $A"
