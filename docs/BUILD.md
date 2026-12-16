# Build instructions
- Linux: Swift 6, sqlite3 development headers, then swift test.
- macOS: Xcode 16+ and Swift; run swift test. For the iOS demo install XcodeGen and run xcodegen generate at repository root. Open Shiori.xcodeproj and select an iOS 17+ simulator.
- Model-free mode is lexical retrieval only. To prepare model assets on a development Mac, use tools/convert_model.py with an exact Hugging Face revision (40 hex characters) and local Python environment; model weights are not committed. Pinned model conversion and smoke parity passed on macOS CI; physical-device validation remains open.
- Run swift run shiori-eval evaluation/smoke.json lexical (or dense/hybrid). Synthetic vectors only; retrieval-only timings, not model performance.

## Optional semantic app build
On a Mac: create a Python 3.11 environment, install tools/requirements.txt, then run `python tools/convert_model.py --revision <exact-40-hex-HF-commit> --out models`. Copy EncoderFP16.mlpackage, vocab.txt, and parity.json from models/ into App/ModelAssets/ (build-time only). Regenerate the Xcode project and build. Xcode compiles the package. The app checks a small parity fixture before enabling dense/hybrid search; lexical and semantic indices are separate, so re-import PDFs after switching model versions. INT8 export is for experiment use, not proof of hardware int8 execution. Model/license review is required before redistributing.

## Model smoke parity and profiling on Mac
Run `swift run -c release shiori-model-check models` after conversion. This validates FP16/INT8 token and embedding smoke parity and measures embedding-only latency for three compute configurations. The separate model-validation workflow uses the recorded pinned upstream revision before downloading, uses a bounded macOS job, and publishes only the JSON report (not weights). No iPhone inference or ANE placement is implied by this check.

For convenience, run `bash tools/prepare_device.sh` on macOS to convert both variants, run the model smoke check, copy assets and generate the project. Local Xcode signing and device execution are still required.
