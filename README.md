# Shiori — On-Device Multilingual Retrieval Engine

A privacy-first Swift retrieval prototype for iOS and macOS. English/Japanese text PDFs first; scanned documents and Bengali are later phases. No network calls in the runtime.

## Build
`swift test` (Linux/macOS; SQLite development headers required on Linux). For iOS, use Xcode 16+ and XcodeGen: run `xcodegen generate` and open Shiori.xcodeproj. The app supports lexical search without a model; semantic/hybrid modes require locally prepared build-time model assets and validated tokenizer parity. See docs/BUILD.md.

## Architecture
PDFKit → bounded page-aware chunks → embedding provider → SQLite transactional index → BM25 / exact cosine / RRF → cited passages. Accelerate is used on Apple platforms. UI depends on engine, never the reverse.

## Evidence
No measured device latency, recall, ANE residency or model-size claim yet. See docs/VALIDATION.md and docs/ARCHITECTURE.md. The synthetic fixture is a smoke test, not a quality benchmark.

## Scope and rights
No third-party weights or external corpus are bundled. Verify licenses and pin model revisions before distribution.
