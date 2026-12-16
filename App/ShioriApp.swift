import SwiftUI
import UniformTypeIdentifiers
import ShioriCore
import ShioriApple
import CoreML

@main struct ShioriApp: App {
    var body: some Scene { WindowGroup { SearchView() } }
}
@MainActor final class SearchModel: ObservableObject {
    @Published var query = ""
    @Published var hits: [SearchHit] = []
    @Published var status = "Opening local index…"
    @Published var busy = true
    @Published var mode: SearchMode = .lexical
    @Published var semanticAvailable = false
    private var engine: SearchEngine?
    func open() async {
        guard engine == nil else { return }
        busy = true; defer { busy = false }
        do {
            let root = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true).appendingPathComponent("Shiori",isDirectory:true)
            try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.completeUntilFirstUserAuthentication])
            var directory = root
            var values = URLResourceValues(); values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            var provider: CoreMLEmbedder?
            var notice = "Offline · lexical mode (model not installed)"
            if Bundle.main.url(forResource:"EncoderFP16",withExtension:"mlmodelc") != nil {
                do {
                    provider = try await ModelAssets.load(bundle:.main,variant:.fp16)
                    semanticAvailable = true
                    mode = .hybrid
                    notice = "Offline · hybrid mode (model smoke parity passed)"
                } catch {
                    notice = "Offline · lexical only (model validation failed)"
                }
            }
            let file = provider.map { "semantic-" + $0.modelID + ".sqlite" } ?? "index.sqlite"
            let store = try SQLiteStore(url:root.appendingPathComponent(file))
            let e = try SearchEngine(store:store,provider:provider); try await e.restore()
            engine = e; status = notice
        } catch { status = "Local index unavailable." }
    }
    func ingest(_ url: URL) async {
        guard !busy, let engine else { return }
        busy = true; defer { busy = false }
        status = "Indexing PDF locally…"
        do {
            let rows = try await Task.detached(priority:.userInitiated){ try PDFIngest.passages(from:url) }.value
            guard let first = rows.first else { throw ShioriError.unsupportedDocument }
            try await engine.replace(documentID:first.documentID,passages:rows)
            hits = []; status = "Indexed \(rows.count) passages · local index"
        } catch { status = "Import failed: use an unlocked text-based PDF under 25 MB." }
    }
    func search() async {
        guard !busy, let engine else { return }
        busy = true; defer { busy = false }
        do { hits = try await engine.search(query,mode:mode); status = "\(hits.count) local matches" }
        catch { hits = []; status = "Search failed. Enter a valid query." }
    }
    func erase() async {
        guard !busy, let engine else { return }
        busy = true; defer { busy = false }
        do { try await engine.erase(); hits = []; status = "Local index cleared." }
        catch { status = "Could not clear index." }
    }
}
struct SearchView: View {
    @StateObject private var model = SearchModel()
    @State private var importing = false
    @State private var confirmErase = false
    @State private var showingBenchmark = false
    var body: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:12) {
                Text("Private document search").font(.headline)
                Text(model.status).font(.caption).foregroundStyle(.secondary)
                HStack {
                    TextField("Search English / 日本語",text:$model.query).textFieldStyle(.roundedBorder).onSubmit { Task { await model.search() } }
                    Button("Search"){ Task { await model.search() } }.disabled(model.busy || model.query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
                if model.semanticAvailable {
                    Picker("Search mode",selection:$model.mode) {
                        ForEach(SearchMode.allCases,id:\.rawValue) { mode in Text(mode.rawValue.capitalized).tag(mode) }
                    }.pickerStyle(.segmented).disabled(model.busy)
                }
                List(model.hits) { hit in
                    VStack(alignment:.leading,spacing:6) {
                        Text(hit.passage.title).font(.headline)
                        Text("Page \(hit.passage.page)").font(.caption)
                        Text(hit.passage.text).font(.body).textSelection(.enabled)
                    }.padding(.vertical,4)
                }.listStyle(.plain)
            }.padding().navigationTitle("Shiori")
                .toolbar {
                    ToolbarItem(placement:.topBarTrailing){ Button("Import PDF"){ importing = true }.disabled(model.busy) }
                    ToolbarItem(placement:.topBarLeading){ Menu("Tools"){ Button("Benchmark"){showingBenchmark = true}; Button("Clear active index",role:.destructive){confirmErase = true} }.disabled(model.busy) }
                }
                .fileImporter(isPresented:$importing,allowedContentTypes:[.pdf]) { result in
                    if case .success(let url) = result { Task { await model.ingest(url) } }
                }
                .confirmationDialog("Clear local index?",isPresented:$confirmErase,titleVisibility:.visible){ Button("Clear index",role:.destructive){ Task { await model.erase() } } }
                .sheet(isPresented:$showingBenchmark){BenchmarkView()}
                .task { await model.open() }
        }
    }
}
