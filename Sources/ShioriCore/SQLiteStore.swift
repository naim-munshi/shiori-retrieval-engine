import Foundation
import CSQLite

public actor SQLiteStore {
    private let db: OpaquePointer
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    public init(url: URL) throws {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK, let handle else {
            if let handle { sqlite3_close(handle) }
            throw ShioriError.storage("Cannot open index")
        }
        do {
            try Self.exec(handle, "PRAGMA busy_timeout=5000; PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL; PRAGMA secure_delete=ON; CREATE TABLE IF NOT EXISTS snapshot (id INTEGER PRIMARY KEY CHECK(id=1), model TEXT NOT NULL, payload BLOB NOT NULL);")
        } catch { sqlite3_close(handle); throw error }
        db = handle
    }
    deinit { sqlite3_close(db) }
    private static func exec(_ db: OpaquePointer, _ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw ShioriError.storage("SQLite operation failed") }
    }
    public func save(_ rows: [IndexedPassage], modelID: String) throws {
        _ = try RetrievalIndex(rows)
        guard !modelID.isEmpty else { throw ShioriError.invalidInput }
        let data = try JSONEncoder().encode(rows)
        guard data.count <= 128_000_000 else { throw ShioriError.invalidInput }
        var s: OpaquePointer?
        guard sqlite3_prepare_v2(db, "INSERT INTO snapshot VALUES(1,?,?) ON CONFLICT(id) DO UPDATE SET model=excluded.model,payload=excluded.payload", -1, &s, nil) == SQLITE_OK, let s else { throw ShioriError.storage("Prepare failed") }
        defer { sqlite3_finalize(s) }
        guard sqlite3_bind_text(s, 1, modelID, -1, Self.transient) == SQLITE_OK else { throw ShioriError.storage("Bind failed") }
        let bound = data.withUnsafeBytes { sqlite3_bind_blob(s, 2, $0.baseAddress, Int32($0.count), Self.transient) }
        guard bound == SQLITE_OK, sqlite3_step(s) == SQLITE_DONE else { throw ShioriError.storage("Save failed") }
    }
    public func load(modelID: String) throws -> [IndexedPassage] {
        var s: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT model,payload FROM snapshot WHERE id=1", -1, &s, nil) == SQLITE_OK, let s else { throw ShioriError.storage("Prepare failed") }
        defer { sqlite3_finalize(s) }
        let rc = sqlite3_step(s)
        if rc == SQLITE_DONE { return [] }
        guard rc == SQLITE_ROW, let model = sqlite3_column_text(s,0), let bytes = sqlite3_column_blob(s,1) else { throw ShioriError.storage("Read failed") }
        guard String(cString: model) == modelID else { throw ShioriError.incompatibleModel }
        let count = Int(sqlite3_column_bytes(s,1))
        guard count > 0, count <= 128_000_000 else { throw ShioriError.storage("Invalid payload") }
        let rows = try JSONDecoder().decode([IndexedPassage].self, from: Data(bytes: bytes, count: count))
        _ = try RetrievalIndex(rows)
        return rows
    }
    public func erase() throws {
        try Self.exec(db, "DELETE FROM snapshot; PRAGMA wal_checkpoint(TRUNCATE); VACUUM; PRAGMA wal_checkpoint(TRUNCATE);")
    }
}
