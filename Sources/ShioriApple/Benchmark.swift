import Foundation
import ShioriCore
#if canImport(CoreML)
import CoreML
import Darwin

public enum Benchmark {
    public struct Item: Codable, Sendable {
        let id: String, documentID: String, title: String
        let page: Int
        let text: String, language: String
        var passage: Passage { .init(id:id,documentID:documentID,title:title,page:page,text:text) }
    }
    public struct Query: Codable, Sendable {
        let id: String, text: String, language: String
        let relevant: [String]
    }
    public struct Fixture: Codable, Sendable {
        let version: String
        let passages: [Item]
        let queries: [Query]
        public static func load(_ url: URL) throws -> Self {
            let f = try JSONDecoder().decode(Self.self,from:Data(contentsOf:url))
            let ids = Set(f.passages.map(\.id))
            guard f.passages.count == 100, ids.count == 100, f.queries.count == 100, Set(f.queries.map(\.id)).count == 100, f.queries.filter({$0.language == "en"}).count == 50, f.queries.filter({$0.language == "ja"}).count == 50, f.queries.allSatisfy({!$0.relevant.isEmpty && Set($0.relevant).isSubset(of:ids)}) else { throw ShioriError.invalidInput }
            return f
        }
    }
    public struct Metrics: Codable, Sendable {
        let mode: String, language: String
        let queries: Int
        let recall_at_5: Double, mrr_at_5: Double, hit_at_5: Double
        let p50_ms: Double, p95_ms: Double
        let empty_results: Int
    }
    public struct Report: Codable, Sendable {
        let fixture: String, model: String, compute_configuration: String, hardware: String, os: String, platform: String
        let passages: Int, model_load_ms: Double, indexing_ms: Double, model_asset_bytes: Int64, resident_memory_bytes_after: UInt64?, thermal_before: Int, thermal_after: Int
        let metrics: [Metrics]
        let warning: String
    }
    private static func hardware() -> String {
        var size = 0
        sysctlbyname("hw.machine",nil,&size,nil,0)
        guard size > 0 else { return "unknown" }
        var buffer = [CChar](repeating:0,count:size)
        let result = buffer.withUnsafeMutableBufferPointer { sysctlbyname("hw.machine",$0.baseAddress,&size,nil,0) }
        return result == 0 ? String(cString:buffer) : "unknown"
    }
    private static func memory() -> UInt64? {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to:&info) {
            $0.withMemoryRebound(to:integer_t.self,capacity:Int(count)) {
                task_info(mach_task_self_,task_flavor_t(MACH_TASK_BASIC_INFO),$0,&count)
            }
        }
        return status == KERN_SUCCESS ? UInt64(info.resident_size) : nil
    }
    public static func assetSize(_ url: URL) -> Int64 {
        guard let en = FileManager.default.enumerator(at:url,includingPropertiesForKeys:[.isRegularFileKey,.fileSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in en {
            if let v = try? file.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey]), v.isRegularFile == true { total += Int64(v.fileSize ?? 0) }
        }
        return total
    }
    public static func run(fixture: Fixture, provider: CoreMLEmbedder, configuration: String, loadMS: Double, modelBytes: Int64) async throws -> Report {
        let thermal = ProcessInfo.processInfo.thermalState.rawValue
        let start = DispatchTime.now().uptimeNanoseconds
        var rows: [IndexedPassage] = []
        for item in fixture.passages {
            try Task.checkCancellation()
            rows.append(.init(passage:item.passage,embedding:try await provider.embed(item.text)))
        }
        let index = try RetrievalIndex(rows)
        let indexing = Double(DispatchTime.now().uptimeNanoseconds-start)/1e6
        // One warmup per mode. Interleave modes per query in deterministic rotated order.
        let warm = fixture.queries[0]
        let vector = try await provider.embed(warm.text)
        for mode in SearchMode.allCases { _ = try index.search(warm.text,embedding:vector,mode:mode,limit:5) }
        struct Observation { let language: String; let recall: Double; let mrr: Double; let time: Double; let empty: Bool }
        var observations: [SearchMode:[Observation]] = [:]
        let modes = SearchMode.allCases
        for (i,q) in fixture.queries.enumerated() {
            try Task.checkCancellation()
            for offset in 0..<modes.count {
                let mode = modes[(i+offset)%modes.count]
                let t = DispatchTime.now().uptimeNanoseconds
                let embedding = mode == .lexical ? nil : try await provider.embed(q.text)
                let hits = try index.search(q.text,embedding:embedding,mode:mode,limit:5)
                let ms = Double(DispatchTime.now().uptimeNanoseconds-t)/1e6
                let relevant = Set(q.relevant)
                let recall = Double(Set(hits.map(\.id)).intersection(relevant).count)/Double(relevant.count)
                let mrr = hits.firstIndex(where:{relevant.contains($0.id)}).map{1/Double($0+1)} ?? 0
                observations[mode,default:[]].append(.init(language:q.language,recall:recall,mrr:mrr,time:ms,empty:hits.isEmpty))
            }
        }
        var metrics: [Metrics] = []
        for mode in modes {
            for language in ["all","en","ja"] {
                let a = observations[mode,default:[]].filter{language == "all" || $0.language == language}
                let n = Double(a.count), times = a.map(\.time).sorted()
                func pct(_ p:Double)->Double { times[Int(ceil(p*n))-1] }
                metrics.append(.init(mode:mode.rawValue,language:language,queries:a.count,recall_at_5:a.map(\.recall).reduce(0,+)/n,mrr_at_5:a.map(\.mrr).reduce(0,+)/n,hit_at_5:Double(a.filter{$0.mrr>0}.count)/n,p50_ms:pct(0.5),p95_ms:pct(0.95),empty_results:a.filter{$0.empty}.count))
            }
        }
        #if targetEnvironment(simulator)
        let platform = "iOS simulator"
        #elseif os(iOS)
        let platform = "physical iOS device"
        #else
        let platform = "macOS"
        #endif
        return .init(fixture:fixture.version,model:provider.modelID,compute_configuration:configuration,hardware:hardware(),os:ProcessInfo.processInfo.operatingSystemVersionString,platform:platform,passages:rows.count,model_load_ms:loadMS,indexing_ms:indexing,model_asset_bytes:modelBytes,resident_memory_bytes_after:memory(),thermal_before:thermal,thermal_after:ProcessInfo.processInfo.thermalState.rawValue,metrics:metrics,warning:"Authored fixture, not independently judged. Query timings include tokenization and inference for dense/hybrid, exclude PDF import, SQLite and UI. RSS snapshot is not peak memory. Compute configuration is not operation residency.")
    }
    public static func json(_ reports: [Report]) throws -> String {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        return String(decoding:try encoder.encode(reports),as:UTF8.self)
    }
}
#endif
