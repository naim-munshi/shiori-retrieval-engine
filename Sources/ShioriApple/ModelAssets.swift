import Foundation
import ShioriCore
#if canImport(CoreML)
import CoreML

public enum ModelVariant: String, Sendable {
    case fp16 = "EncoderFP16"
    case int8 = "EncoderINT8"
}
public enum ModelAssets {
    private struct Fixture: Decodable {
        let text: String
        let ids: [Int32]
        let mask: [Int32]
        let embedding: [Float]
    }
    private struct Manifest: Decodable {
        let model: String
        let revision: String
        let cases: [Fixture]
    }
    public static func load(bundle: Bundle, variant: ModelVariant, units: MLComputeUnits = .all) async throws -> CoreMLEmbedder {
        guard let compiled = bundle.url(forResource:variant.rawValue,withExtension:"mlmodelc"),
              let vocab = bundle.url(forResource:"vocab",withExtension:"txt"),
              let fixture = bundle.url(forResource:"parity",withExtension:"json") else { throw ShioriError.modelUnavailable }
        return try await load(compiled:compiled,vocabulary:vocab,fixture:fixture,variant:variant,units:units)
    }
    public static func load(compiled: URL, vocabulary: URL, fixture: URL, variant: ModelVariant, units: MLComputeUnits = .all) async throws -> CoreMLEmbedder {
        let manifest = try JSONDecoder().decode(Manifest.self,from:Data(contentsOf:fixture))
        guard manifest.model == "sentence-transformers/distiluse-base-multilingual-cased-v2",
              manifest.revision.range(of:"^[0-9a-f]{40}$",options:.regularExpression) != nil,
              manifest.cases.count >= 4 else { throw ShioriError.incompatibleModel }
        let tokenizer = try WordPiece(vocabulary:vocabulary)
        let model = try CoreMLEmbedder(compiledModel:compiled,tokenizer:tokenizer,modelID:manifest.revision + "-" + variant.rawValue,units:units)
        for item in manifest.cases {
            let encoded = try tokenizer.encode(item.text)
            guard encoded.ids == item.ids, encoded.mask == item.mask, item.embedding.count == 512 else { throw ShioriError.incompatibleModel }
            let actual = try await model.embed(item.text)
            let expected = try VectorMath.normalized(item.embedding)
            let cosine = zip(actual,expected).reduce(0.0) { $0 + Double($1.0) * Double($1.1) }
            // Provisional smoke gate, not a held-out retrieval quality assertion.
            guard cosine >= (variant == .fp16 ? 0.99 : 0.98) else { throw ShioriError.incompatibleModel }
        }
        return model
    }
}
#endif
