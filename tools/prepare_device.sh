#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "macOS required"; exit 1; }
command -v python3.11 >/dev/null || { echo "Install Python 3.11 first"; exit 1; }
command -v xcodegen >/dev/null || { echo "Install XcodeGen first"; exit 1; }
xcodebuild -version
python3.11 -m venv .venv
.venv/bin/python -m pip install -r tools/requirements.txt
.venv/bin/python tools/convert_model.py --revision bfe45d0732ca50787611c0fe107ba278c7f3f889 --out models
swift run -c release shiori-model-check models
mkdir -p App/ModelAssets
for name in EncoderFP16.mlpackage EncoderINT8.mlpackage vocab.txt parity.json; do
  test -e "models/$name"
  # ditto updates local generated assets without deleting user files.
  ditto "models/$name" "App/ModelAssets/$name"
done
xcodegen generate
echo "Open Shiori.xcodeproj, choose your signing team and connected iPhone, then run Release. See docs/DEVICE_BENCHMARK.md."
