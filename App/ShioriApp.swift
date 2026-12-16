import SwiftUI
import UniformTypeIdentifiers
import ShioriCore
import ShioriApple

@main struct ShioriApp: App {
    var body: some Scene { WindowGroup { SearchView() } }
}
@MainActor final class SearchModel: ObservableObject {
    @Published var query = ""
    @Published var hits: [SearchHit] = []
    @Published var status = "Opening local index…"
    @Published var busy = true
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
            let store = try SQLiteStore(url:root.appendingPathComponent("index.sqlite"))
            let e = try SearchEngine(store:store); try await e.restore()
            engine = e; status = "Offline · lexical mode (model not installed)"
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
            hits = []; status = "Indexed \(rows.count) passages · lexical mode"
        } catch { status = "Import failed: use an unlocked text-based PDF under 25 MB." }
    }
    func search() async {
        guard !busy, let engine else { return }
        busy = true; defer { busy = false }
        do { hits = try await engine.search(query); status = "\(hits.count) local matches" }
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
    var body: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:12) {
                Text("Private document search").font(.headline)
                Text(model.status).font(.caption).foregroundStyle(.secondary)
                HStack {
                    TextField("Search English / 日本語",text:$model.query).textFieldStyle(.roundedBorder).onSubmit { Task { await model.search() } }
                    Button("Search"){ Task { await model.search() } }.disabled(model.busy || model.query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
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
                    ToolbarItem(placement:.topBarLeading){ Button("Clear",role:.destructive){ confirmErase = true }.disabled(model.busy) }
                }
                .fileImporter(isPresented:$importing,allowedContentTypes:[.pdf]) { result in
                    if case .success(let url) = result { Task { await model.ingest(url) } }
                }
                .confirmationDialog("Clear local index?",isPresented:$confirmErase,titleVisibility:.visible){ Button("Clear index",role:.destructive){ Task { await model.erase() } } }
                .task { await model.open() }
        }
    }
}
