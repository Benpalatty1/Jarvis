import Foundation

/// Handy prints log lines and then one JSON object holding the transcript.
public func transcriptText(fromHandyOutput output: String) -> String? {
    struct Result: Decodable { let text: String }
    for line in output.split(whereSeparator: \.isNewline).reversed() {
        if let result = try? JSONDecoder().decode(Result.self, from: Data(line.utf8)) { return result.text }
    }
    return nil
}
