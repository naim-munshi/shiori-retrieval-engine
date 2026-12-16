import Foundation
import ShioriCore
import ShioriApple
#if canImport(CoreML)
import CoreML
@main struct Run {
    static func main() async throws {
        guard CommandLine.arguments.count == 3 else { throw ShioriError.invalidInput }
        let root = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let fixture = try Benchmark.Fixture.load(URL(fileURLWithPath:CommandLine.arguments[2]))
        var reports: [Benchmark.Report] = []
        for variant in [ModelVariant.fp16,.int8] {
            let package = root.appendingPathComponent(variant.rawValue+".mlpackage")
            let compiled = try await MLModel.compileModel(at:package)
            defer { try? FileManager.default.removeItem(at:compiled) }
            let start = DispatchTime.now().uptimeNanoseconds
            let model = try await ModelAssets.load(compiled:compiled,vocabulary:root.appendingPathComponent("vocab.txt"),fixture:root.appendingPathComponent("parity.json"),variant:variant,units:.all)
            let load = Double(DispatchTime.now().uptimeNanoseconds-start)/1e6
            reports.append(try await Benchmark.run(fixture:fixture,provider:model,configuration:"all",loadMS:load,modelBytes:Benchmark.assetSize(compiled)))
        }
        print(try Benchmark.json(reports))
    }
}
#else
@main struct Run { static func main() throws { throw ShioriError.modelUnavailable } }
#endif
