import Testing
@testable import JarvisCore

@Test func escapeCancelsOnlyWhileBusy() {
    var watch = EscapeWatch()
    #expect(watch.handle(.init(isDown: true)) == .pass)
    #expect(!watch.isNeeded)
    watch.busy = true
    #expect(watch.isNeeded)
    #expect(watch.handle(.init(isDown: true)) == .cancel)
}

@Test func holdingEscapeDoesNotLeakIntoOtherApps() {
    var watch = EscapeWatch()
    watch.busy = true
    #expect(watch.handle(.init(isDown: true)) == .cancel)
    watch.busy = false
    #expect(watch.isNeeded)  // Until the key comes up.
    #expect(watch.handle(.init(isDown: true)) == .swallow)
    #expect(watch.handle(.init(isDown: false)) == .swallow)
    #expect(!watch.isNeeded)
    #expect(watch.handle(.init(isDown: true)) == .pass)
}

@Test func leavesOtherEscapesAlone() {
    var watch = EscapeWatch()
    watch.busy = true
    #expect(watch.handle(.init(isDown: true, isEscape: false)) == .pass)
    #expect(watch.handle(.init(isDown: true, fromJarvis: true)) == .pass)
    #expect(watch.handle(.init(isDown: true, withModifiers: true)) == .pass)  // Command+Option+Esc is Force Quit.
    #expect(watch.handle(.init(isDown: false)) == .pass)  // Went down before Jarvis was busy.
}
