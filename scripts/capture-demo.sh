#!/bin/sh
# Rebuild docs/media/screenshot*.png and docs/media/demo.mp4 from the app itself.
#
#   sh scripts/capture-demo.sh
#
# Needs: blood (~/.blood/bin), ffmpeg, and the Bloodshot CLI (dev channel) on PATH or BLOODSHOT=path:
#   BLOODSHOT_INSTALL_CHANNEL=dev BLOODSHOT_INSTALL_DIR="$HOME/.local" \
#     sh -c 'curl -fsSL https://anoma.ly/release/bloodshot/cli/stable/install | sh'
#
# Steps: tools/capture renders 226 headless frames of a scripted app session (Plan -> Results +
# chart hover -> Pessimistic scenario -> Monte Carlo on demand -> Report -> light theme +
# Appearance menu -> Results) as BMPs; ffmpeg joins them into a base clip; bloodshot `project`
# adds the title/tagline/outro overlays and renders docs/media/demo.mp4 + the stills.
set -eu
export PATH="$HOME/.blood/bin:$PATH"
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
bs="${BLOODSHOT:-bloodshot}"
work="${CAPTURE_DIR:-/tmp/bloodloss-demo}"
mkdir -p "$work/frames" "$root/docs/media"
rm -f "$work/frames/"*.bmp
cd "$root"
blood build tools/capture -o "$work/capture" >/dev/null
CAPTURE_DIR="$work" "$work/capture"
n=$(cat "$work/frames.txt")
echo "captured $n frames"
( cd "$work" && ffmpeg -loglevel error -y -framerate 15 -i frames/f%04d.bmp \
    -vf "scale=1600:1200:flags=lanczos,format=yuv420p" -c:v libx264 -crf 16 -preset medium \
    -movflags +faststart base.mp4 )
( cd "$work" && "$bs" project init base.mp4 --rate 15 --size 1600x1200 -o project.json --replace >/dev/null )
( cd "$work" && "$bs" project apply project.json -o titled.json \
    --ops "$(cat "$root/tools/capture/demo-title-ops.json")" >/dev/null )
( cd "$work" && "$bs" project render titled.json -o "$root/docs/media/demo.mp4" --codec h264 --quality 20 >/dev/null )
( cd "$work" && "$bs" project still titled.json --at f100 -o "$root/docs/media/screenshot.png" >/dev/null )
( cd "$work" && "$bs" project still titled.json --at f190 -o "$root/docs/media/screenshot-light.png" >/dev/null )
echo "wrote docs/media/demo.mp4, screenshot.png, screenshot-light.png"
