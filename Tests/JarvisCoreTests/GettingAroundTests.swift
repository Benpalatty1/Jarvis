import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Clo close Google Chrome.", Command.quit("google chrome")), ("Exit Chrome", .quit("chrome")), ("Shut Spotify", .quit("spotify")),
    ("Close down Chrome", .quit("chrome")), ("Close the Chrome app", .quit("chrome")),
    ("Go Google Maps", .open("google maps")),
    ("Close my tabs", .tab(.closeAll)), ("Close all of my tabs.", .tab(.closeAll)), ("Close every tab", .tab(.closeAll)),
    ("Close all my tabs on Chrome", .tab(.closeAll)), ("Close the other tabs", .tab(.closeOthers)), ("Close all tabs except this one", .tab(.closeOthers)),
    ("Close the YouTube tab", .tab(.close("youtube"))), ("Close the first tab", .tab(.closeNumber(1))), ("Close three tabs", .repeated(.closeTab, 3)),
    ("Go to the YouTube tab", .tab(.go("youtube"))), ("Switch to the Auto Trader tab", .tab(.go("auto trader"))),
    ("Go to the second tab", .tab(.goNumber(2))), ("Go to the last tab", .tab(.goNumber(9))), ("Open tab three", .tab(.goNumber(3))),
    ("Go to the next tab", .press(.nextTab)), ("Switch tabs", .press(.nextTab)), ("Open a new tab", .press(.newTab)),
    ("Close that", .press(.closeTab)), ("Go back a page", .press(.back)), ("Go back twice", .repeated(.back, 2)), ("Take me back", .press(.back)),
    ("Go back to Chrome", .open("chrome")), ("Next tab three times", .repeated(.nextTab, 3)),
    ("Scroll down", .scroll(1)), ("Scroll down a bit", .scroll(0.4)), ("Scroll down a lot", .scroll(3)), ("Keep scrolling", .scroll(1)),
    ("Go down", .scroll(1)), ("Scroll up a little bit", .scroll(-0.4)), ("Scroll up", .scroll(-1)), ("Page down", .scroll(1)),
    ("Next window", .press(.nextWindow)), ("Zoom in", .press(.zoomIn)), ("Zoom out", .press(.zoomOut)), ("Press down", .press(.down)),
    ("Press space", .press(.space)), ("Go left", .press(.left)),
    ("Switch app", .previousApp), ("Go back to the last app", .previousApp),
    ("Show all windows", .open("mission control")), ("Show desktop", .hideAll), ("Minimise everything", .hideAll),
    ("Next desktop", .press(.nextDesktop)), ("Maximise this window", .arrange(.fill)), ("Move this window to the left", .arrange(.left)),
    ("Put this on the right side", .arrange(.right)),
    ("Close everything", .quitAll(confirmed: false)), ("Close all apps", .quitAll(confirmed: false)), ("Yes, close everything", .quitAll(confirmed: true)),
    ("Set destination to E14 0RQ", .directions("e14 0rq")), ("Directions to Birmingham airport", .directions("birmingham airport")),
    ("How do I get to the Bullring?", .directions("the bullring")),
] as [(String, Command)])
func getsAround(transcript: String, expected: Command) {
    #expect(parseSteps(transcript) == [expected])
}

@Test func chainsGettingAround() {
    #expect(parseSteps("Close this tab and scroll down") == [.press(.closeTab), .scroll(1)])
    #expect(parseSteps("Go to the YouTube tab and click the first video") == [.tab(.go("youtube")), .click("first video")])
}

@Test func findsTabsByName() {
    let tabs = ["New & Used Cars for Sale - Autotrader UK", "(1) lofi beats - YouTube", "Inbox (3) - Gmail", "YouTube Music"]
    #expect(matchingTab("auto trader", in: tabs) == 0)
    #expect(matchingTab("youtube", in: tabs) == 3 || matchingTab("youtube", in: tabs) == 1)
    #expect(matchingTab("gmail", in: tabs) == 2)
    #expect(matchingTab("netflix", in: tabs) == nil)
}

@Test func tabNamesMayContainAnd() {
    #expect(parseSteps("Go to the Pride and Prejudice tab") == [.tab(.go("pride and prejudice"))])
    #expect(parseSteps("Close the Pride and Prejudice tab") == [.tab(.close("pride and prejudice"))])
    #expect(parseSteps("Open YouTube and close the Gmail tab") == [.open("youtube"), .tab(.close("gmail"))])
}

@Test func questionAfterOpeningIsItsOwnStep() {
    #expect(parseSteps("Check my new emails and tell me what are they about").first == .open("emails"))
}
