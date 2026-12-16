import Foundation
import ShioriCore
import ShioriApple
#if canImport(CoreML)
import CoreML

@main struct ModelCheck {
    static func main() async throws {
        guard CommandLine.arguments.count == 2 else { throw ShioriError.invalidInput }
        let root = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        var reports: [[String:Any]] = []
        for variant in [ModelVariant.fp16, .int8] {
            let package = root.appendingPathComponent(variant.rawValue + ".mlpackage")
            let compiled = try await MLModel.compileModel(at:package)
            defer { try? FileManager.default.removeItem(at:compiled) }
            for (label,units) in [("cpuOnly",MLComputeUnits.cpuOnly),("cpuAndGPU",.cpuAndGPU),("all",.all)] {
                let provider = try await ModelAssets.load(compiled:compiled,vocabulary:root.appendingPathComponent("vocab.txt"),fixture:root.appendingPathComponent("parity.json"),variant:variant,units:units)
                let queries = ["Private document retrieval.","日本語の文書検索","A café in 東京。"]
                for query in queries { _ = try await provider.embed(query) }
                var times: [Double] = []
                for _ in 0..<10 {
                    for query in queries {
                        let start = DispatchTime.now().uptimeNanoseconds
                        _ = try await provider.embed(query)
                        times.append(Double(DispatchTime.now().uptimeNanoseconds-start)/1e6)
                    }
                }
                times.sort()
                func pct(_ p: Double) -> Double { times[Int(ceil(p*Double(times.count)))-1] }
                reports.append(["variant":variant.rawValue,"model_id":provider.modelID,"configuration":label,"parity":"passed smoke fixtures","samples":times.count,"embedding_only_p50_ms":pct(0.5),"embedding_only_p95_ms":pct(0.95)])
            }
        }
        let result: [String:Any] = ["os":ProcessInfo.processInfo.operatingSystemVersionString,"runner":"macOS; not an iPhone benchmark","warning":"Compute configuration does not prove operation residency. Embedding-only timings on smoke inputs.","results":reports]
        print(String(decoding:try JSONSerialization.data(withJSONObject:result,options:[.prettyPrinted,.sortedKeys]),as:UTF8.self))
    }
}
#else
@main struct ModelCheck {
    static func main() throws { throw ShioriError.modelUnavailable }
}
#endif
