#!/bin/sh
# Download public Ada course text onto this computer and keep the pieces that compile.
# The copies stay in the destination folder. They are not part of this repository.
dest=${1:-$HOME/Desktop/ada-corpus}
cd "$(dirname "$0")/.." || exit 1
exec python3 tools/keep_ada_examples.py "$dest"
