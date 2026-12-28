#!/bin/sh
# Build the browser bundle: compile the BloodLoss web surface to WebAssembly (apps/web/surface.wasm).
# The JS host, ui.wgsl and index.html in apps/web are committed; only surface.wasm is built.
set -eu
export PATH="$HOME/.blood/bin:$PATH"
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
blood pkg lock
# Optimise for size and speed: --opt z shrinks the wasm from ~2.0 MB to ~1.3 MB (faster
# download and compile in the browser) with the same step times; --lto full trims it further.
blood build bloodloss.web --cdylib --release --opt z --lto full --target wasm32-unknown-unknown -o apps/web/surface.wasm
echo "built apps/web/surface.wasm"
