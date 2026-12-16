# Shiori — On-Device Multilingual Retrieval Engine

A privacy-first Swift retrieval prototype for iOS and macOS. English/Japanese text PDFs first; scanned documents and Bengali are later phases. No network calls in the runtime.

## Build
`swift test` (Linux/macOS; SQLite development headers required on Linux). For iOS, use Xcode 16+ and XcodeGen: run `xcodegen generate` and open Shiori.xcodeproj. The app supports lexical search without a model; semantic/hybrid modes require locally prepared build-time model assets and validated tokenizer parity. See docs/BUILD.md.

## Architecture
PDFKit → bounded page-aware chunks → embedding provider → SQLite transactional index → BM25 / exact cosine / RRF → cited passages. Accelerate is used on Apple platforms. UI depends on engine, never the reverse.

## Evidence
Linux/macOS core and iOS simulator CI passed on commit 767e6a0; [Core ML FP16/INT8 smoke parity and macOS latency](https://github.com/naim-munshi/shiori-retrieval-engine/actions/runs/49747161375) passed all three compute configurations. macOS embedding-only p95 (all): FP16 103.15 ms, INT8 85.26 ms. Not iPhone timings. A frozen authored EN/JA 100-query fixture and real Core ML retrieval evaluation are included; results pending current CI. See [dataset card](evaluation/DATA_CARD.md), [device verification](docs/DEVICE_BENCHMARK.md), and [model provenance](docs/MODEL.md).

## Scope and rights
No third-party weights or external corpus are bundled. Verify licenses and pin model revisions before distribution.
