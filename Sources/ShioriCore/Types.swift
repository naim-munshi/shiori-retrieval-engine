import Foundation

public enum ShioriError: Error, Equatable {
    case invalidInput, invalidVector, duplicateID, incompatibleModel, storage(String), unsupportedDocument, modelUnavailable
}
public struct Passage: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let documentID: String
    public let title: String
    public let page: Int
    public let text: String
    public init(id: String, documentID: String, title: String, page: Int, text: String) {
        self.id = id; self.documentID = documentID; self.title = title; self.page = page; self.text = text
    }
}
public struct IndexedPassage: Codable, Sendable, Equatable {
    public let passage: Passage
    public let embedding: [Float]?
    public init(passage: Passage, embedding: [Float]? = nil) { self.passage = passage; self.embedding = embedding }
}
public struct SearchHit: Sendable, Identifiable {
    public var id: String { passage.id }
    public let passage: Passage
    public let score: Double
}
public enum SearchMode: String, CaseIterable, Sendable { case lexical, dense, hybrid }
public protocol EmbeddingProvider: Sendable {
    var modelID: String { get }
    var dimension: Int { get }
    func embed(_ text: String) async throws -> [Float]
}
public enum Chunker {
    public static func split(documentID: String, title: String, page: Int, text: String, size: Int = 240, overlap: Int = 40) throws -> [Passage] {
        guard !documentID.isEmpty, page > 0, size > 0, size <= 4096, overlap >= 0, overlap < size, text.utf8.count <= 2_000_000 else { throw ShioriError.invalidInput }
        let chars = Array(text)
        var chunks: [Passage] = []
        var start = 0
        while start < chars.count {
            let end = min(start + size, chars.count)
            let value = String(chars[start..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty {
                chunks.append(Passage(id: "\(documentID):\(page):\(start)", documentID: documentID, title: title, page: page, text: value))
            }
            if end == chars.count { break }
            start += size - overlap
        }
        return chunks
    }
}
