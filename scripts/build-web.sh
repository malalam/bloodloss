#!/bin/sh
# Build the browser bundle: compile the BloodLoss web surface to WebAssembly (apps/web/surface.wasm).
# The JS host, ui.wgsl and index.html in apps/web are committed; only surface.wasm is built.
set -eu
export PATH="$HOME/.blood/bin:$PATH"
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
blood pkg lock
blood build bloodloss.web --cdylib --target wasm32-unknown-unknown -o apps/web/surface.wasm
echo "built apps/web/surface.wasm"
