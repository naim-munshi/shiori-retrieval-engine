# Architecture decision record v0.1
- Swift package boundary: portable ShioriCore, platform adapters ShioriApple, native app, evaluation CLI.
- Actor-owned mutable index, immutable retrieval snapshots, serialize writes and reject overlapping mutations. One engine per database; multi-process writers not supported.
- Local SQLite stores a single transactional snapshot with model identity. Appropriate for initial small-corpus prototype, not a scalable row-oriented vector database. Bounded corpus: 10,000 chunks and 128 MB encoded snapshot.
- Exact cosine avoids approximate recall loss and ANN build complexity. Apple Accelerate dot product; scalar portable reference. BM25 on word and CJK unigram/bigram tokens. Deterministic ID tie-break; RRF k=60 with top 100 per ranker.
- PDF identity SHA-256, page-based citations, bounded file/page/chunk sizes. Text extraction only. Character chunks may exceed model token limit; measure truncation and redesign token-aware chunking before quality claims.
- Model contract: 128 token IDs/mask, 512 dimensional normalized embedding. Candidate distiluse-base-multilingual-cased-v2; require exact revision, HF tokenizer parity and model output parity. Model-free lexical mode must be explicitly labeled.
- Threat model: malicious PDF, oversized input, corrupted local index, model mismatch, untrusted model assets, accidental network/backup exposure. No telemetry, no network runtime; no strong secure deletion guarantee on flash. Native app must use private protected storage, exclude user data from backup, and avoid logging content.
- MVP: EN/JA; Bengali OCR, ANN, generative answers and cloud synchronization excluded.
