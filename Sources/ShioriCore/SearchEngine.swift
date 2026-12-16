import Foundation

// One engine instance per index. Reject overlapping mutations to avoid lost updates across actor reentrancy.
public actor SearchEngine {
    private let store: SQLiteStore
    private let provider: (any EmbeddingProvider)?
    private var rows: [IndexedPassage] = []
    private var index: RetrievalIndex
    private var busy = false
    private var ready = false
    public init(store: SQLiteStore, provider: (any EmbeddingProvider)? = nil) throws {
        self.store = store; self.provider = provider; self.index = try RetrievalIndex([])
    }
    private var modelID: String { provider?.modelID ?? "lexical-v1" }
    public func restore() async throws {
        guard !busy else { throw ShioriError.invalidInput }
        busy = true; defer { busy = false }
        let loaded = try await store.load(modelID: modelID)
        let checked = try RetrievalIndex(loaded)
        rows = loaded; index = checked; ready = true
    }
    public func replace(documentID: String, passages: [Passage]) async throws {
        guard ready, !busy, !documentID.isEmpty, !passages.isEmpty, passages.allSatisfy({ $0.documentID == documentID }), passages.count <= 10_000 else { throw ShioriError.invalidInput }
        busy = true; defer { busy = false }
        var next = rows.filter { $0.passage.documentID != documentID }
        guard next.count + passages.count <= 10_000 else { throw ShioriError.invalidInput }
        for p in passages {
            try Task.checkCancellation()
            if let provider {
                let vector = try await provider.embed(p.text)
                guard vector.count == provider.dimension else { throw ShioriError.invalidVector }
                next.append(.init(passage: p, embedding: try VectorMath.normalized(vector)))
            } else { next.append(.init(passage: p)) }
        }
        let checked = try RetrievalIndex(next)
        try Task.checkCancellation()
        try await store.save(next, modelID: modelID)
        rows = next; index = checked
    }
    public func search(_ query: String, mode: SearchMode = .lexical, limit: Int = 5) async throws -> [SearchHit] {
        guard ready, !busy, query.utf8.count <= 8192, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ShioriError.invalidInput }
        let snapshot = index
        if mode == .lexical { return try snapshot.search(query, mode: mode, limit: limit) }
        guard let provider else { throw ShioriError.modelUnavailable }
        let vector = try await provider.embed(query)
        return try snapshot.search(query, embedding: vector, mode: mode, limit: limit)
    }
    public func erase() async throws {
        guard ready, !busy else { throw ShioriError.invalidInput }
        busy = true; defer { busy = false }
        try await store.erase()
        rows = []; index = try RetrievalIndex([])
    }
}
