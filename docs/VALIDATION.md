# Acceptance gates
1. Swift unit tests on Linux/macOS, iOS simulator build, cancellation/transaction/malformed input tests.
2. Pin model revision and licenses. Compare tokenizer IDs to upstream for EN/JA including Unicode, punctuation, long inputs; compare Core ML FP16 and INT8 embeddings to Python using cosine and retrieval parity. No claim until passed.
3. Freeze separate development/test query sets (100+ judged queries, target 100 licensed PDFs). Record content hashes, page-level relevance judgments, split rules and model revision. Report per-language Recall@5, MRR@5, empty results; compare BM25/dense/hybrid under identical corpus.
4. Physical device: model cold/warm load, p50/p95 end-to-end query latency (including tokenization and inference), indexing throughput, peak memory, model size, OS/device, power/thermal conditions. Use repeated randomized trials; report compute-unit configuration separately from measured operation placement. Xcode model performance reports and Instruments are required for residency evidence.
5. Airplane mode, local import/search/delete/relaunch, backup exclusion, file protection, network and logging audit. Do not equate SQLite deletion with physical secure erase.
6. Release only after Apple build, real model parity, held-out eval, physical device profile, rights review, and user-facing documentation. Current synthetic smoke fixture is not benchmark evidence.

The Core ML workflow is a reproducible macOS smoke test, not a physical-device benchmark or quality evaluation. Model revision is resolved once per run and recorded. Before final release pin the accepted exact revision, freeze a rights-cleared evaluation corpus, and repeat the experiments on the target iPhone.

Prototype evaluation v1: 100 authored text records and 100 questions, separate from the two-query smoke test. No independent judgments or real PDFs are implied. Model revision is now pinned. The shared benchmark runs actual Core ML embeddings and reports per-language metrics; physical-device run and external validity remain separate gates.

Verified authored 100-query results and limitations: see docs/RELEASE_STATUS.md and evaluation/results/macos-authored-v1.json. This does not close independently judged real-PDF or physical-device gates.
