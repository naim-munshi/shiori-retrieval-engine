import Foundation
import ShioriCore

struct Query: Decodable { let text: String; let relevant: [String]; let embedding: [Float]? }
struct Fixture: Decodable { let passages: [IndexedPassage]; let queries: [Query] }
@main struct Evaluation {
    static func main() throws {
        guard CommandLine.arguments.count == 3, let mode = SearchMode(rawValue:CommandLine.arguments[2]) else {
            throw ShioriError.invalidInput
        }
        let fixture = try JSONDecoder().decode(Fixture.self,from:Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1])))
        guard !fixture.queries.isEmpty else { throw ShioriError.invalidInput }
        let index = try RetrievalIndex(fixture.passages)
        let known = Set(fixture.passages.map{$0.passage.id})
        var times: [Double] = [], recalls: [Double] = [], reciprocal: [Double] = []
        for q in fixture.queries {
            let relevant = Set(q.relevant)
            guard !relevant.isEmpty, relevant.isSubset(of:known) else { throw ShioriError.invalidInput }
            let start = DispatchTime.now().uptimeNanoseconds
            let hits = try index.search(q.text,embedding:q.embedding,mode:mode,limit:5)
            times.append(Double(DispatchTime.now().uptimeNanoseconds-start)/1e6)
            recalls.append(Double(Set(hits.map(\.id)).intersection(relevant).count)/Double(relevant.count))
            reciprocal.append(hits.firstIndex(where:{relevant.contains($0.id)}).map{1/Double($0+1)} ?? 0)
        }
        times.sort()
        func percentile(_ p: Double) -> Double { times[max(0,Int(ceil(p*Double(times.count)))-1)] }
        let report: [String:Any] = ["mode":mode.rawValue,"queries":times.count,"chunks":fixture.passages.count,"recall_at_5":recalls.reduce(0,+)/Double(recalls.count),"mrr_at_5":reciprocal.reduce(0,+)/Double(reciprocal.count),"retrieval_only_p50_ms":percentile(0.5),"retrieval_only_p95_ms":percentile(0.95),"os":ProcessInfo.processInfo.operatingSystemVersionString,"warning":"Excludes model inference, storage and UI. Fixture quality must be independently validated."]
        print(String(decoding:try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]),as:UTF8.self))
    }
}
