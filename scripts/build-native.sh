#!/bin/sh
# Build the native desktop app (macOS arm64 / Linux / Windows) to ./bloodloss-native.
set -eu
export PATH="$HOME/.blood/bin:$PATH"
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root/apps/native"
blood pkg lock
blood build -o "$root/bloodloss-native"
echo "built $root/bloodloss-native"
