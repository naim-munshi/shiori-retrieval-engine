import Foundation
import ShioriCore
#if canImport(PDFKit)
import PDFKit
import CryptoKit

public enum PDFIngest {
    public static func passages(from url: URL) throws -> [Passage] {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size > 0, size <= 25_000_000 else { throw ShioriError.invalidInput }
        let data = try Data(contentsOf: url)
        guard data.count <= 25_000_000, let pdf = PDFDocument(data: data), !pdf.isLocked, pdf.pageCount > 0, pdf.pageCount <= 500 else { throw ShioriError.unsupportedDocument }
        let id = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        var output: [Passage] = []
        for i in 0..<pdf.pageCount {
            try Task.checkCancellation()
            guard let text = pdf.page(at:i)?.string, !text.isEmpty else { continue }
            output += try Chunker.split(documentID:id, title:url.lastPathComponent, page:i+1, text:text)
            guard output.count <= 10_000 else { throw ShioriError.invalidInput }
        }
        guard !output.isEmpty else { throw ShioriError.unsupportedDocument }
        return output
    }
}
#endif
