import Foundation
import Testing
@testable import JarvisCore

@Test func readsAPlan() {
    let plan = Plan(reply: """
    ```json
    {"steps":[{"do":"url","v":"https://www.myvue.com/film/avengers-doomsday"},{"do":"wait"},{"do":"click","n":12},{"do":"click","v":"Birmingham"},{"do":"type","n":3,"v":"B1 1AA"},{"do":"key","v":"enter"},{"do":"app","v":"Notes"},{"do":"jarvis","v":"volume 30"}],"more":true,"say":""}
    ```
    """)
    #expect(plan?.steps == [.url(URL(string: "https://www.myvue.com/film/avengers-doomsday")!), .wait, .click(12, ""), .click(nil, "Birmingham"),
                            .type("B1 1AA", into: 3), .command(.press(.enter)), .command(.open("Notes")), .command(.volume(30))])
    #expect(plan?.more == true)
}

@Test(arguments: [
    "sorry, I can't", #"{"steps":[{"do":"shell","v":"rm -rf /"}],"more":false}"#,
    #"{"steps":[{"do":"url","v":"file:///etc/passwd"}]}"#, #"{"steps":[{"do":"url","v":"javascript:alert(1)"}]}"#,
    #"{"steps":[{"do":"jarvis","v":"yes, close everything"}]}"#, #"{"steps":[{"do":"jarvis","v":"run shortcut wipe"}]}"#,
    #"{"steps":[{"do":"key","v":"cmd+q"}]}"#,
])
func refusesPlansItDoesNotUnderstand(reply: String) { #expect(Plan(reply: reply) == nil) }

@Test func knowsWhenClaudeCouldNotDoIt() {
    #expect(Plan(reply: #"{"steps":[],"say":"That wouldn't open.","ok":false}"#)?.ok == false)
    #expect(Plan(reply: #"{"steps":[],"say":"It's Friday."}"#)?.ok == true)
}

@Test func neverPressesButtonsThatSpendMoney() {
    for label in ["Pay now", "Place order", "Buy it now", "Confirm purchase", "Checkout", "Pay for 2 tickets"] {
        #expect(!mayPress(label, said: "go ahead and pay for it, buy it, confirm the order and checkout"))
    }
    #expect(mayPress("Buy tickets", said: "find me tickets"))
    #expect(mayPress("Reject all", said: "find me tickets"))
}

@Test func pressesOtherRiskyButtonsOnlyWhenAsked() {
    #expect(!mayPress("Send", said: "write to Sam saying hi"))
    #expect(mayPress("Send", said: "write to Sam saying hi and send it"))
    #expect(!mayPress("Delete", said: "open the first email"))
    #expect(mayPress("Delete", said: "delete the first email"))
    #expect(!mayPress("Accept all", said: "find me a car"))
}

@Test func returnKeyOnlySearchesUnlessAskedToSend() {
    #expect(mayPressReturn(in: "Search", isSearchBox: true, said: "find a lamp"))
    #expect(mayPressReturn(in: "Enter postcode", isSearchBox: false, said: "find a cinema"))
    #expect(!mayPressReturn(in: "Type a message", isSearchBox: false, said: "tell Sam I'm late"))
    #expect(mayPressReturn(in: "Type a message", isSearchBox: false, said: "send Sam I'm late"))
    #expect(!mayPressReturn(in: nil, isSearchBox: false, said: "tell Sam I'm late"))
}

@Test func instantCommandsStayOnTheMac() {
    for said in ["Pause", "Volume 30", "Close Google Chrome", "Close all my tabs", "Scroll down", "Play Headlines by Drake", "Go back", "Mute", "Lock my laptop"] {
        #expect(isInstant(parseSteps(said)), "\(said)")
    }
    for said in ["Find me Avengers tickets on Vue", "Make the two my address", "How do I make money", "Set destination to E14 0RQ", "Open Auto Trader and search for a BMW", "Email Sam saying hi"] {
        #expect(!isInstant(parseSteps(said)), "\(said)")
    }
}

@Test func readsStepsForMacApps() {
    let plan = Plan(reply: #"{"steps":[{"do":"settings","v":"wallpaper"},{"do":"open","n":4},{"do":"click","x":310,"y":96},{"do":"set","n":7,"v":"70"},{"do":"menu","v":"File > Export…"}],"more":true}"#)
    #expect(plan?.steps == [.settings("wallpaper"), .doubleClick(4), .clickAt(310, 96), .set(7, 70), .menu(["File", "Export…"])])
    #expect(Plan(reply: #"{"steps":[{"do":"set","n":7,"v":"loud"}]}"#) == nil)
    #expect(Plan(reply: #"{"steps":[{"do":"menu","v":"File"}]}"#) == nil)
}

@Test func leavesSecurityAndPowerAlone() {
    for label in ["Firewall", "FileVault", "Turn Off FileVault…", "Find My Mac", "Lockdown Mode"] { #expect(!mayPress(label, said: "turn off the firewall and filevault")) }
    #expect(!mayPress("Shut Down…", said: "change my wallpaper"))
    #expect(mayPress("Restart…", said: "restart my mac"))
    #expect(!mayPress("Empty Bin", said: "open my downloads"))
    #expect(mayPress("Show recent apps in Dock", said: "hide recent apps"))
}

@Test func findsMoreSettingsPages() {
    for page in ["wallpaper", "dock", "desktop and dock", "appearance", "trackpad", "mouse", "privacy", "lock screen", "focus", "menu bar", "screen saver", "storage"] {
        #expect(settingsURL(page + " settings") != nil, "\(page)")
    }
}
