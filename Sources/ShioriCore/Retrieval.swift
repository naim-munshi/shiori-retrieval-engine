import Foundation
#if canImport(Accelerate)
import Accelerate
#endif

public enum VectorMath {
    public static func normalized(_ vector: [Float]) throws -> [Float] {
        guard !vector.isEmpty, vector.allSatisfy({ $0.isFinite }) else { throw ShioriError.invalidVector }
        let norm = sqrt(vector.reduce(0.0) { $0 + Double($1) * Double($1) })
        guard norm.isFinite, norm > 0 else { throw ShioriError.invalidVector }
        return vector.map { Float(Double($0) / norm) }
    }
    static func dot(_ a: [Float], _ b: [Float]) -> Double {
        #if canImport(Accelerate)
        var result: Float = 0
        vDSP_dotpr(a, 1, b, 1, &result, vDSP_Length(a.count))
        return Double(result)
        #else
        return zip(a,b).reduce(0.0) { $0 + Double($1.0) * Double($1.1) }
        #endif
    }
}
public enum LexicalTokenizer {
    // CJK characters + adjacent bigrams; whitespace-delimited words elsewhere.
    public static func tokens(_ value: String) -> [String] {
        var output: [String] = [], word = "", previous: String?
        func flush() { if !word.isEmpty { output.append(word); word = "" } }
        for scalar in value.precomposedStringWithCompatibilityMapping.lowercased().unicodeScalars {
            let n = scalar.value
            let cjk = (0x3040...0x30ff).contains(n) || (0x3400...0x9fff).contains(n) || (0xff66...0xff9d).contains(n)
            if cjk {
                flush()
                let s = String(scalar)
                output.append(s)
                if let previous { output.append(previous + s) }
                previous = s
            } else {
                previous = nil
                if CharacterSet.alphanumerics.contains(scalar) || CharacterSet.nonBaseCharacters.contains(scalar) { word.unicodeScalars.append(scalar) }
                else { flush() }
            }
        }
        flush()
        return output
    }
}
public struct RetrievalIndex: Sendable {
    let rows: [IndexedPassage]
    let termCounts: [[String:Int]]
    let lengths: [Int]
    let df: [String:Int]
    let average: Double
    let dimension: Int?
    public init(_ input: [IndexedPassage]) throws {
        guard input.count <= 10_000 else { throw ShioriError.invalidInput }
        var ids = Set<String>(), rows: [IndexedPassage] = [], d: Int?
        var counts: [[String:Int]] = [], lengths: [Int] = [], df: [String:Int] = [:]
        for item in input {
            let p = item.passage
            guard !p.id.isEmpty, !p.documentID.isEmpty, p.page > 0, !p.text.isEmpty, p.text.utf8.count <= 32_768 else { throw ShioriError.invalidInput }
            guard ids.insert(p.id).inserted else { throw ShioriError.duplicateID }
            let v = try item.embedding.map { try VectorMath.normalized($0) }
            if let v {
                if let d, d != v.count { throw ShioriError.invalidVector }
                d = v.count
            }
            rows.append(.init(passage: p, embedding: v))
            let terms = LexicalTokenizer.tokens(p.text)
            let count = Dictionary(terms.map { ($0,1) }, uniquingKeysWith: +)
            counts.append(count); lengths.append(terms.count)
            for term in count.keys { df[term, default: 0] += 1 }
        }
        self.rows = rows; self.termCounts = counts; self.lengths = lengths; self.df = df; self.dimension = d
        self.average = max(1, Double(lengths.reduce(0,+)) / Double(max(1, rows.count)))
    }
    public func search(_ query: String, embedding: [Float]? = nil, mode: SearchMode = .lexical, limit: Int = 5) throws -> [SearchHit] {
        guard limit > 0, limit <= 100, query.utf8.count <= 8192, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ShioriError.invalidInput }
        if rows.isEmpty { return [] }
        let terms = Set(LexicalTokenizer.tokens(query)).sorted()
        func ranked(_ scores: [(Int, Double)]) -> [(Int,Double)] {
            scores.sorted { a,b in a.1 == b.1 ? rows[a.0].passage.id < rows[b.0].passage.id : a.1 > b.1 }
        }
        var lexical: [(Int,Double)] = []
        if mode != .dense {
            for i in rows.indices {
                var score = 0.0
                for term in terms {
                    let tf = Double(termCounts[i][term, default: 0])
                    if tf == 0 { continue }
                    let freq = Double(df[term, default: 0])
                    let idf = log(1 + (Double(rows.count) - freq + 0.5) / (freq + 0.5))
                    score += idf * tf * 2.2 / (tf + 1.2 * (0.25 + 0.75 * Double(lengths[i]) / average))
                }
                if score > 0 { lexical.append((i,score)) }
            }
            lexical = ranked(lexical)
        }
        var dense: [(Int,Double)] = []
        if mode != .lexical {
            guard let embedding, let dimension, embedding.count == dimension, rows.allSatisfy({ $0.embedding != nil }) else { throw ShioriError.invalidVector }
            let vector = try VectorMath.normalized(embedding)
            dense = ranked(rows.indices.compactMap { i in rows[i].embedding.map { (i, VectorMath.dot(vector, $0)) } })
        }
        let result: [(Int,Double)]
        switch mode {
        case .lexical: result = lexical
        case .dense: result = dense
        case .hybrid:
            var fused: [Int:Double] = [:]
            for list in [lexical, dense] {
                for (rank, pair) in list.prefix(100).enumerated() { fused[pair.0, default: 0] += 1 / Double(61 + rank) }
            }
            result = ranked(fused.map { ($0.key,$0.value) })
        }
        return result.prefix(limit).map { SearchHit(passage: rows[$0.0].passage, score: $0.1) }
    }
}
