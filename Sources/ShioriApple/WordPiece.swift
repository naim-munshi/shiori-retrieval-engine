import Foundation
#if canImport(CoreML)
import ShioriCore

// Cased BERT basic tokenizer + greedy WordPiece. Deliberately no lowercasing or accent stripping.
public struct WordPiece: LocalTokenizer {
    private let vocab: [String:Int32]
    private let cls: Int32, sep: Int32, pad: Int32, unk: Int32
    public init(vocabulary: URL) throws {
        let raw = try String(contentsOf:vocabulary, encoding:.utf8)
        var map: [String:Int32] = [:]
        for (i,token) in raw.split(separator:"\n", omittingEmptySubsequences:false).enumerated() {
            let word = String(token).trimmingCharacters(in:.newlines)
            if !word.isEmpty { map[word] = Int32(i) }
        }
        guard let cls = map["[CLS]"], let sep = map["[SEP]"], let pad = map["[PAD]"], let unk = map["[UNK]"] else { throw ShioriError.invalidInput }
        self.vocab = map; self.cls = cls; self.sep = sep; self.pad = pad; self.unk = unk
    }
    private func basic(_ text: String) -> [String] {
        var words: [String] = [], word = ""
        func flush() { if !word.isEmpty { words.append(word); word = "" } }
        for s in text.unicodeScalars {
            let n = s.value
            if CharacterSet.whitespacesAndNewlines.contains(s) { flush(); continue }
            if n == 0 || n == 0xfffd || CharacterSet.controlCharacters.contains(s) { continue }
            let chinese = (0x4e00...0x9fff).contains(n) || (0x3400...0x4dbf).contains(n) || (0x20000...0x2a6df).contains(n) || (0x2a700...0x2b73f).contains(n) || (0x2b740...0x2b81f).contains(n) || (0x2b820...0x2ceaf).contains(n) || (0xf900...0xfaff).contains(n) || (0x2f800...0x2fa1f).contains(n)
            let punctuation = (33...47).contains(n) || (58...64).contains(n) || (91...96).contains(n) || (123...126).contains(n) || CharacterSet.punctuationCharacters.contains(s)
            if chinese || punctuation { flush(); words.append(String(s)) }
            else { word.unicodeScalars.append(s) }
        }
        flush(); return words
    }
    public func encode(_ text: String) throws -> (ids:[Int32],mask:[Int32]) {
        guard text.utf8.count <= 32768 else { throw ShioriError.invalidInput }
        var ids: [Int32] = [cls]
        for word in basic(text) {
            let chars = Array(word.unicodeScalars)
            if chars.count > 100 { ids.append(unk) }
            else {
                var pieces: [Int32] = [], start = 0
                while start < chars.count {
                    var end = chars.count
                    var found: Int32?
                    while end > start {
                        let part = (start == 0 ? "" : "##") + String(String.UnicodeScalarView(chars[start..<end]))
                        if let token = vocab[part] { found = token; break }
                        end -= 1
                    }
                    guard let found else { pieces = [unk]; break }
                    pieces.append(found); start = end
                }
                ids += pieces
            }
            if ids.count >= 127 { break }
        }
        ids = Array(ids.prefix(127)); ids.append(sep)
        let count = ids.count
        ids += Array(repeating:pad,count:128-count)
        return (ids, Array(repeating:1,count:count) + Array(repeating:0,count:128-count))
    }
}
#endif
