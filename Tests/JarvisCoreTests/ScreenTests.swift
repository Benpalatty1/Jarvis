import CoreGraphics
import Testing
@testable import JarvisCore

private func item(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat = 100, _ height: CGFloat = 16) -> ScreenItem {
    ScreenItem(text: text, box: CGRect(x: x, y: y, width: width, height: height))
}

@Test func joinsTitleWithTextBelow() {
    let grouped = groupLines([item("hi", 75, 123, 12), item("Tom", 75, 101, 30), item("Send", 900, 650, 40), item("Mum", 74, 180, 30, 11), item("Don't forget", 75, 201)])
    #expect(grouped.map(\.text) == ["Tom / hi", "Mum / Don't forget", "Send"])
    #expect(grouped[0].box == CGRect(x: 75, y: 101, width: 30, height: 38))
}
@Test func keepsSeparateRowsApart() {
    #expect(groupLines([item("Tom", 75, 100), item("Priya", 75, 175)]).count == 2)
}
@Test func describesItemsWithNumbersAndPosition() {
    let text = describe([item("Tom / hi", 20, 100), item("Send", 900, 600)], width: 1000, limit: 1000)
    #expect(text == "1. [left] Tom / hi\n2. [right] Send")
    #expect(describe([item("Tom / hi", 20, 100), item("Send", 900, 600)], width: 1000, limit: 20) == "1. [left] Tom / hi")
}
@Test func exactWordsOnScreenNeedNoGuess() {
    let items = [item("Send feedback", 0, 0), item("Send", 0, 50)]
    #expect(exactItem("send", in: items)?.text == "Send")
    #expect(exactItem("person saying hi", in: items) == nil)
}
@Test(arguments: [("Send", true), ("Delete chat", true), ("Buy now", true), ("Place order", true), ("Voice call", true),
                  ("Tom / hi", false), ("Landlord / Please pay the rent by Friday", false), ("Settings", false)])
func riskyButtonsAreNotGuessed(label: String, risky: Bool) {
    #expect(isRiskyButton(label) == risky)
}
@Test func parsesDescriptions() {
    #expect(parseSteps("Click the 'person saying hi'.") == [.click("person saying hi")])
    #expect(parseSteps("Click on the person saying \"hi\"") == [.click("person saying hi")])
    #expect(parseSteps("Select the chat with Tom") == [.click("chat with tom")])
    #expect(parseSteps("Select all") == [.press(.selectAll)])
}
