import SwiftUI
import CoreML
import ShioriApple

struct BenchmarkView: View {
    @State private var running = false
    @State private var report = ""
    @State private var status = "Install both model variants to run the 100-query offline benchmark."
    @State private var task: Task<Void,Never>?
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Text("Offline benchmark").font(.title2.bold())
            Text(status).font(.caption)
            Button(running ? "Running…" : "Run FP16 and INT8") {
                running = true; report = ""; status = "Indexing and evaluating local fixture…"
                task = Task {
                    do {
                        guard let url = Bundle.main.url(forResource:"fixture-v1",withExtension:"json") else { throw CocoaError(.fileNoSuchFile) }
                        let fixture = try Benchmark.Fixture.load(url)
                        var results: [Benchmark.Report] = []
                        for variant in [ModelVariant.fp16,.int8] {
                            for (label,units) in [("cpuOnly",MLComputeUnits.cpuOnly),("cpuAndGPU",.cpuAndGPU),("all",.all)] {
                                status = "Running \(variant.rawValue) · \(label)…"
                                let start = DispatchTime.now().uptimeNanoseconds
                                let model = try await ModelAssets.load(bundle:.main,variant:variant,units:units)
                                let load = Double(DispatchTime.now().uptimeNanoseconds-start)/1e6
                                guard let compiled = Bundle.main.url(forResource:variant.rawValue,withExtension:"mlmodelc") else { throw CocoaError(.fileNoSuchFile) }
                                results.append(try await Benchmark.run(fixture:fixture,provider:model,configuration:label,loadMS:load,modelBytes:Benchmark.assetSize(compiled)))
                            }
                        }
                        report = try Benchmark.json(results); status = "Completed. Share the measured JSON report."
                    } catch is CancellationError { status = "Cancelled; no complete report." }
                    catch { status = "Benchmark unavailable: model assets or parity validation failed." }
                    running = false
                }
            }.buttonStyle(.borderedProminent).disabled(running)
            if running { Button("Cancel"){task?.cancel()} }
            if !report.isEmpty {
                ShareLink(item:report) { Label("Share benchmark JSON",systemImage:"square.and.arrow.up") }
                ScrollView { Text(report).font(.system(.caption,design:.monospaced)).textSelection(.enabled) }
            }
            Spacer(minLength:0)
        }.padding().onDisappear{task?.cancel()}
    }
}
