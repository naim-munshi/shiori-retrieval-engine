import Foundation
import XCTest
@testable import ShioriCore

final class CoreTests: XCTestCase {
    func p(_ id: String, _ text: String, _ v: [Float]? = nil) -> IndexedPassage {
        .init(passage:.init(id:id,documentID:"d",title:"test.pdf",page:1,text:text),embedding:v)
    }
    func testLexicalEnglishJapanese() throws {
        let index = try RetrievalIndex([p("a","Swift offline retrieval"),p("b","東京の大学で情報工学を学ぶ")])
        XCTAssertEqual(try index.search("offline").first?.id,"a")
        XCTAssertEqual(try index.search("情報工学").first?.id,"b")
        XCTAssertTrue(try index.search("unrelated").isEmpty)
    }
    func testDenseHybridAndDeterministicTies() throws {
        let index = try RetrievalIndex([p("b","search",[1,0]),p("a","search",[1,0]),p("c","other",[0,1])])
        XCTAssertEqual(try index.search("search",embedding:[1,0],mode:.dense).map(\.id),["a","b","c"])
        XCTAssertEqual(try index.search("search",embedding:[1,0],mode:.hybrid).first?.id,"a")
    }
    func testInvalidVectorsAndDuplicates() throws {
        XCTAssertThrowsError(try RetrievalIndex([p("a","x",[0,0])]))
        XCTAssertThrowsError(try RetrievalIndex([p("a","x",[.nan,1])]))
        XCTAssertThrowsError(try RetrievalIndex([p("a","x"),p("a","y")]))
        XCTAssertThrowsError(try RetrievalIndex([p("a","x",[1]),p("b","y",[1,0])]))
        let index = try RetrievalIndex([p("a","x",[1,0])])
        XCTAssertThrowsError(try index.search("x",embedding:[1],mode:.dense))
    }
    func testPageChunking() throws {
        let result = try Chunker.split(documentID:"d",title:"t",page:2,text:"abcdefghij",size:4,overlap:1)
        XCTAssertEqual(result.map(\.text),["abcd","defg","ghij"])
        XCTAssertTrue(result.allSatisfy{$0.page == 2})
        XCTAssertThrowsError(try Chunker.split(documentID:"d",title:"t",page:1,text:"a",size:4,overlap:4))
    }
    func testPersistenceAndErase() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:dir) }
        let url = dir.appendingPathComponent("index.sqlite")
        let store = try SQLiteStore(url:url)
        let rows = [p("a","offline",[1,0])]
        try await store.save(rows,modelID:"m1")
        let reopened = try SQLiteStore(url:url)
        let loaded = try await reopened.load(modelID:"m1")
        XCTAssertEqual(loaded,rows)
        do { _ = try await reopened.load(modelID:"m2"); XCTFail("must reject mismatch") } catch { XCTAssertEqual(error as? ShioriError,.incompatibleModel) }
        try await store.erase()
        let empty = try await store.load(modelID:"m1")
        XCTAssertTrue(empty.isEmpty)
    }
    func testEngineRestoreReplace() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { for suffix in ["","-wal","-shm"] { try? FileManager.default.removeItem(atPath:url.path+suffix) } }
        let engine = try SearchEngine(store:SQLiteStore(url:url))
        try await engine.restore()
        try await engine.replace(documentID:"d",passages:[p("a","first").passage])
        try await engine.replace(documentID:"d",passages:[p("b","second").passage])
        let results = try await engine.search("first")
        XCTAssertTrue(results.isEmpty)
        let second = try await engine.search("second")
        XCTAssertEqual(second.first?.id,"b")
    }
}
