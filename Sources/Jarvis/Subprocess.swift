import Foundation

struct ProcessResult: Sendable {
    let status: Int32
    let output: String
    let errors: String
    let timedOut: Bool
}

/// Runs a program with arguments passed as an array, never through a shell.
/// Output goes to files so a chatty or orphaned child cannot block us on a pipe.
func runProcess(_ path: String, _ arguments: [String], timeout: TimeInterval,
                killOnTimeout: Bool = true) async throws -> ProcessResult {
    try await withCheckedThrowingContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            continuation.resume(with: Result {
                let files = FileManager.default
                let folder = files.temporaryDirectory.appendingPathComponent("jarvis-" + UUID().uuidString)
                try files.createDirectory(at: folder, withIntermediateDirectories: true)
                defer { try? files.removeItem(at: folder) }
                let outURL = folder.appendingPathComponent("out"), errURL = folder.appendingPathComponent("err")
                files.createFile(atPath: outURL.path, contents: nil)
                files.createFile(atPath: errURL.path, contents: nil)

                let process = Process()
                process.executableURL = URL(fileURLWithPath: path)
                process.arguments = arguments
                process.standardInput = FileHandle.nullDevice
                process.standardOutput = try FileHandle(forWritingTo: outURL)
                process.standardError = try FileHandle(forWritingTo: errURL)
                let done = DispatchSemaphore(value: 0)
                process.terminationHandler = { _ in done.signal() }
                try process.run()

                let timedOut = done.wait(timeout: .now() + timeout) == .timedOut
                if timedOut && killOnTimeout { process.terminate() }
                return ProcessResult(
                    status: timedOut ? -1 : process.terminationStatus,
                    output: (try? String(contentsOf: outURL, encoding: .utf8)) ?? "",
                    errors: (try? String(contentsOf: errURL, encoding: .utf8)) ?? "",
                    timedOut: timedOut)
            })
        }
    }
}
