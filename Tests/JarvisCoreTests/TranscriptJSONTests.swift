import Testing
@testable import JarvisCore

@Test func readsTextAfterLogLines() {
    let output = """
    [2026-12-30][INFO] loading {model}
    {"load_ms":83,"text":"Play headlines by Drake."}
    """
    #expect(transcriptText(fromHandyOutput: output) == "Play headlines by Drake.")
}
@Test func silenceGivesEmptyText() {
    #expect(transcriptText(fromHandyOutput: #"{"text":""}"#) == "")
}
@Test func noResultGivesNil() {
    #expect(transcriptText(fromHandyOutput: "[ERROR] model not installed") == nil)
}
