# Build instructions
- Linux: Swift 6, sqlite3 development headers, then swift test.
- macOS: Xcode 16+ and Swift; run swift test. For the iOS demo install XcodeGen and run xcodegen generate at repository root. Open Shiori.xcodeproj and select an iOS 17+ simulator.
- Model-free mode is lexical retrieval only. To prepare model assets on a development Mac, use tools/convert_model.py with an exact Hugging Face revision (40 hex characters) and local Python environment; model weights are not committed. Model conversion, tokenizer parity and quantization are not verified until the Apple gates pass.
- Run swift run shiori-eval evaluation/smoke.json lexical (or dense/hybrid). Synthetic vectors only; retrieval-only timings, not model performance.
