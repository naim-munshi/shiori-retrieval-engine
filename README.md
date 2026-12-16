# Shiori — On-Device Multilingual Retrieval Engine

Privacy-first document retrieval for Apple platforms. A modular Swift engine with a native iOS demonstration, local PDF ingestion, exact vector and lexical retrieval, and reproducible evaluation.

**Status:** prototype under development; no device benchmark or accuracy claim is made.

## Scope
English and Japanese text PDFs first. Bengali and scanned PDF OCR are subsequent work. No cloud runtime, account, analytics or remote document processing.

## Architecture
Document ingestion → page-aware chunks → embedding provider → persistent index → exact cosine / BM25 → reciprocal rank fusion → cited passages. UI depends on engine, never the reverse.

## Quality gates
Deterministic unit tests; persistence integrity; cancellation and bounded inputs; real model tokenizer/pooling parity; held-out retrieval evaluation; physical-device CPU/GPU/ANE profiling. See `docs/ARCHITECTURE.md`.

## License
No third-party model is bundled. Verify model and corpus licenses before redistribution.
