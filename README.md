# Shiori — On-Device Multilingual Retrieval Engine

Privacy-first Swift retrieval prototype for iOS and macOS. English/Japanese text PDFs, local inference and page citations. No server runtime. Scanned documents and Bengali are out of scope.

**Portfolio preview — macOS measured, physical iPhone verification pending.**

[CI](https://github.com/naim-munshi/shiori-retrieval-engine/actions/workflows/ci.yml) · [Model evaluation](https://github.com/naim-munshi/shiori-retrieval-engine/actions/runs/49748688749) · [Architecture](docs/ARCHITECTURE.md) · [Device test](docs/DEVICE_BENCHMARK.md)

## Measured results
100 authored EN/JA queries, 100 text records, two relevant bilingual passages per query. macOS arm64, pinned DistilUSE, all compute units configuration.

| Method | Recall@5 | Hit@5 | MRR@5 | p95 query ms |
|---|---:|---:|---:|---:|
| BM25 (FP16 run) | 31.5% | 63% | 0.481 | 0.51 |
| FP16 dense | 78.5% | 91% | 0.677 | 86.11 |
| INT8 dense | 78.5% | 90% | 0.666 | 83.26 |
| FP16 hybrid RRF | 42.5% | 83% | 0.629 | 88.73 |
| INT8 hybrid RRF | 41.5% | 81% | 0.625 | 90.83 |

INT8 compiled model assets: 135.45 MB vs FP16 269.76 MB (49.8% smaller). Dense is the default after model validation; hybrid remains an experimental option. This is a product choice based on the authored fixture, not a held-out claim. Query timings include inference for dense/hybrid but exclude PDF import, SQLite and UI. No actual ANE residency, peak memory, real-PDF generalization or iPhone performance claim. [Raw results and provenance](evaluation/results/macos-authored-v1.json) · [Dataset card](evaluation/DATA_CARD.md) · [Release gates](docs/RELEASE_STATUS.md).

## Quick start
`swift test` (Linux/macOS; SQLite dev headers on Linux). For a lexical-only iOS demo: install Xcode 16+ and XcodeGen, run `xcodegen generate`, open Shiori.xcodeproj. For semantic and benchmark builds on Mac, run `bash tools/prepare_device.sh` with Python 3.11 and XcodeGen installed, then open the generated project and choose your signing team and device. See [build instructions](docs/BUILD.md).

## Architecture
PDFKit → bounded page-aware chunks → embedding provider → SQLite transactional index → exact cosine / BM25 / RRF → cited passages. Accelerate on Apple platforms; modular Swift package with separate UI and evaluation harness.

No model weights or external corpus bundled. See [model provenance](docs/MODEL.md).
