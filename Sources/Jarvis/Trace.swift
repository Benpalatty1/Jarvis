import Foundation
import JarvisCore
import Observation

/// Which instruction the current work belongs to, so one that's still stopping can't write in a newer one's log.
enum TraceContext { @TaskLocal static var run: UUID? }

/// Records what happens to each instruction, for the live view. It stays in memory and is gone when Jarvis quits.
@MainActor @Observable
final class Trace {
    static let shared = Trace()
    private(set) var runs: [RunLog] = []

    static func start() -> UUID {
        let run = RunLog()
        shared.runs = shared.runs.suffix(59) + [run]
        return run.id
    }

    static func clear() { shared.runs.removeAll { $0.state != .running } }

    private static func change(_ id: UUID? = TraceContext.run, _ edit: (inout RunLog, Double) -> Void) {
        guard let id, let index = shared.runs.lastIndex(where: { $0.id == id }) else { return }
        edit(&shared.runs[index], Date().timeIntervalSince(shared.runs[index].started))
    }

    static func heard(_ words: String) { change { run, _ in run.heard = words } }

    static func note(_ who: RunLog.Who, _ title: String, _ detail: String = "", more: String = "", ok: Bool = true) {
        change { $0.note(who, title, detail: detail, more: more, ok: ok, at: $1) }
    }

    static func begin(_ who: RunLog.Who, _ title: String, _ detail: String = "", more: String = "") -> Int {
        var step = -1
        change { step = $0.begin(who, title, detail: detail, more: more, at: $1) }
        return step
    }

    static func end(_ step: Int, _ detail: String? = nil, more: String? = nil, ok: Bool = true) {
        change { $0.end(step, detail: detail, more: more, ok: ok, at: $1) }
    }

    static func finish(_ result: String, _ state: RunLog.State) { finish(TraceContext.run, result, state) }
    static func finish(_ id: UUID?, _ result: String, _ state: RunLog.State) {
        change(id) { $0.finish(result, state, at: $1) }
    }
}
