import Foundation
import ShioriCore
#if canImport(CoreML)
import CoreML

// Asset contract: 128 Int32 token IDs and mask, 512 normalized Float outputs.
// Tokenizer parity must be validated against the exact pinned upstream revision.
public protocol LocalTokenizer: Sendable {
    func encode(_ text: String) throws -> (ids: [Int32], mask: [Int32])
}
public actor CoreMLEmbedder: EmbeddingProvider {
    public nonisolated let modelID: String
    public nonisolated let dimension = 512
    private let model: MLModel
    private let tokenizer: any LocalTokenizer
    public init(compiledModel: URL, tokenizer: any LocalTokenizer, modelID: String, units: MLComputeUnits = .all) throws {
        guard !modelID.isEmpty else { throw ShioriError.invalidInput }
        let config = MLModelConfiguration(); config.computeUnits = units
        model = try MLModel(contentsOf: compiledModel, configuration: config)
        self.tokenizer = tokenizer; self.modelID = modelID
    }
    public func embed(_ text: String) async throws -> [Float] {
        try Task.checkCancellation()
        let tokens = try tokenizer.encode(text)
        guard tokens.ids.count == 128, tokens.mask.count == 128 else { throw ShioriError.invalidInput }
        let ids = try MLMultiArray(shape:[1,128], dataType:.int32)
        let mask = try MLMultiArray(shape:[1,128], dataType:.int32)
        for i in 0..<128 { ids[i] = NSNumber(value:tokens.ids[i]); mask[i] = NSNumber(value:tokens.mask[i]) }
        let input = try MLDictionaryFeatureProvider(dictionary:["input_ids":MLFeatureValue(multiArray:ids), "attention_mask":MLFeatureValue(multiArray:mask)])
        let prediction = try await model.prediction(from: input)
        guard let vector = prediction.featureValue(for:"embedding")?.multiArrayValue, vector.count == dimension else { throw ShioriError.invalidVector }
        return try VectorMath.normalized((0..<dimension).map { vector[$0].floatValue })
    }
}
#endif
