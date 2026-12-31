import CoreGraphics
import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Search Auto Trader for a BMW 3 Series.", [Command.searchSite("bmw 3 series", site: "auto trader")]),
    ("Find me a BMW 3 Series on Auto Trader", [.searchSite("bmw 3 series", site: "auto trader")]),
    ("Open Auto Trader and search for a BMW and then the model 3 Series.", [.searchSite("bmw and then the model 3 series", site: "auto trader")]),
    ("Open Auto Trader, click BMW, then click 3 Series", [.searchSite("bmw 3 series", site: "auto trader")]),
    ("Open Auto Trader, BMW, 3 Series.", [.searchSite("bmw 3 series", site: "auto trader")]),
    ("Open Auto Trader and click sign in", [.open("auto trader"), .click("sign in")]),
    ("Open Chrome, go to eBay and look for a desk lamp", [.open("chrome"), .searchSite("desk lamp", site: "ebay")]),
    ("Search Amazon for a desk lamp and click the first one", [.searchSite("desk lamp", site: "amazon"), .click("first one")]),
    ("Open YouTube and search for lofi beats, then click the first video", [.search("lofi beats", youtube: true), .click("first video")]),
    ("Search for auto trader", [.search("auto trader", youtube: false)]),
    ("Search for things to do on Saturday", [.search("things to do on saturday", youtube: false)]),
    ("Type BMW in the search box and press enter", [.click("search box"), .type("BMW"), .press(.enter)]),
    ("Minimise Claude", [.hide("claude")]),
] as [(String, [Command])])
func parsesWholeTasks(transcript: String, expected: [Command]) {
    #expect(parseSteps(transcript) == expected)
}

@Test(arguments: [
    ("bmw 3 series", "make=BMW&model=3%20Series"),
    ("bmw and then the model three series", "make=BMW&model=3%20Series"),
    ("diesel automatic bmw 3 series under £10000 from 2016 with less than 80000 miles",
     "make=BMW&model=3%20Series&price-to=10000&year-from=2016&maximum-mileage=80000&transmission=Automatic&fuel-type=Diesel"),
    ("volkswagen golf under ten grand", "make=Volkswagen&model=Golf&price-to=10000"),
    ("vw golf under 7.5k", "make=Volkswagen&model=Golf&price-to=7500"),
    ("bmw m340i", "make=BMW&keywords=m340i"),
    ("mercedes a class", "make=Mercedes-Benz&model=A%20Class"),
    ("convertible", "keywords=convertible"),
])
func buildsCarSearches(spoken: String, query: String) {
    #expect(siteSearchURL(spoken, site: "Autotrader")?.absoluteString == "https://www.autotrader.co.uk/car-search?" + query)
}

@Test func buildsOtherSiteSearches() {
    #expect(siteSearchURL("desk lamp & bulb", site: "ebay")?.absoluteString == "https://www.ebay.co.uk/sch/i.html?_nkw=desk%20lamp%20%26%20bulb")
    #expect(siteSearchURL("x", site: "nowhere") == nil)
    #expect(siteURL("auto trader")?.absoluteString == "https://www.autotrader.co.uk")
}

@Test func keepsThousandsTogether() {
    #expect(parseSteps("Find a BMW under £10,000 on Auto Trader") == [.searchSite("bmw under £10000", site: "auto trader")])
}

@Test func readsPositions() {
    #expect(Position("first link") == Position(index: 0, kind: .result))
    #expect(Position("third chart") == Position(index: 2, kind: .chat))
    #expect(Position("2nd result") == Position(index: 1, kind: .result))
    #expect(Position("first name") == nil)
    #expect(Position("send") == nil)
}

@Test func findsNthChat() {
    func item(_ text: String, _ x: CGFloat, _ y: CGFloat) -> ScreenItem { ScreenItem(text: text, box: CGRect(x: x, y: y, width: 100, height: 40)) }
    let items = [item("Chats", 20, 10), item("Tom / hi", 75, 100), item("16:30", 300, 100), item("Mum / milk", 75, 180), item("Tom / online", 700, 10)]
    #expect(nthChat(1, in: items, width: 1000)?.text == "Mum / milk")
    #expect(nthChat(5, in: items, width: 1000) == nil)
    #expect(withoutTimes(items).map(\.text) == ["Chats", "Tom / hi", "Mum / milk", "Tom / online"])
}

@Test func noticesTheWrongLanguage() {
    #expect(isWrongAlphabet("Клик Хело, хау а ю."))
    #expect(!isWrongAlphabet("Play Beyoncé."))
}

@Test(arguments: [
    ("Search for Auto Trader, go into the site and search for a BMW 3 Series",
     [Command.search("auto trader", youtube: false), .click("first result"), .searchHere("bmw 3 series")]),
    ("Search for BBC Good Food, then click the first link, then search for lasagne",
     [.search("bbc good food", youtube: false), .click("first link"), .searchHere("lasagne")]),
    ("Search for Auto Trader and click on it and then search for BMW",
     [.search("auto trader", youtube: false), .click("first result"), .searchHere("bmw")]),
    ("Open Wikipedia and search for Alan Turing", [.searchSite("alan turing", site: "wikipedia")]),
    ("Open bbcgoodfood.com and search for lasagne", [.open("bbcgoodfood.com"), .searchHere("lasagne")]),
    ("In make, search for BMW.", [.searchHere("bmw")]),
    ("Search this site for lamps", [.searchHere("lamps")]),
    ("Open Chrome and search for cats", [.open("chrome"), .search("cats", youtube: false)]),
] as [(String, [Command])])
func searchesInsideWhateverSiteWasOpened(transcript: String, expected: [Command]) {
    #expect(parseSteps(transcript) == expected)
}

@Test func recognisesSitesByAddress() {
    #expect(searchableSite(at: URL(string: "https://www.autotrader.co.uk/cars")!) == "autotrader")
    #expect(searchableSite(at: URL(string: "https://en.wikipedia.org/wiki/Main_Page")!) == "wikipedia")
    #expect(searchableSite(at: URL(string: "https://notebay.co.uk")!) == nil)
}

@Test func findsListingsByTheirAddresses() {
    let links = ["https://a.co/cars", "https://a.co/help/contact", "https://a.co/car-details/202611027529864?x=1", "https://a.co/car-details/202611027529864?x=2",
                 "https://a.co/dealers/12345", "https://a.co/car-details/202611027500001", "https://a.co/car-details/202611027500002"].map { URL(string: $0)! }
    #expect(listingIndexes(links) == [2, 5, 6])
    #expect(listingIndexes(Array(links.prefix(2))) == [])
}

@Test func firstVideoMeansAVideo() {
    #expect(Position("first video")?.wantsVideo == true)
    #expect(Position("first car")?.wantsListing == true)
    #expect(Position("first link")?.wantsListing == false)
    #expect(isVideo(URL(string: "https://www.youtube.com/watch?v=abc")!))
    #expect(!isVideo(URL(string: "https://www.youtube.com/channel/abc")!))
}

@Test func noticesCookieWalls() {
    #expect(isConsentWall(["Privacy Policy.", "Reject & Pay", "Accept All & Continue", "sign in"]))
    #expect(isConsentWall(["Before you continue", "Reject all", "Accept all"]))
    #expect(!isConsentWall(["Home", "Accept", "Search"]))
}

@Test func prefersResultsThatMatchTheSearch() {
    let results = [PageLink("Wildlife Trust - Protect Our Local Nature", "worcswildlifetrust.co.uk"), PageLink("A Conservation Charity for Birds", "rspb.org.uk"),
                   PageLink("RSPB Shop", "shopping.rspb.org.uk")]
    #expect(resultIndex(0, for: "the rspb", in: results) == 1)
    #expect(resultIndex(1, for: "the rspb", in: results) == 2)
    #expect(resultIndex(2, for: "the rspb", in: results) == 2)
    #expect(resultIndex(0, for: nil, in: results) == 0)
    let trusts = [PageLink("Wildlife Trust", "wildlife.org"), PageLink("National Trust: Home", "nationaltrust.org.uk")]
    #expect(resultIndex(0, for: "national trust", in: trusts) == 1)
    #expect(resultIndex(0, for: "auto trader", in: [PageLink("Cars", "cars.com"), PageLink("Autotrader UK", "autotrader.co.uk")]) == 1)
    #expect(resultIndex(5, for: "x", in: results) == nil)
}

@Test func findsMatchingLinksWhenNothingIsAHeading() {
    let links = [PageLink("Home", ""), PageLink("Renew or replace your adult passport", ""), PageLink("Passport fees", "")]
    #expect(matchingLinks("passport renewal", in: links) == [1, 2])
}

@Test func tellsSiteSearchFromOtherBoxes() {
    #expect(isSiteSearchBox("Search  all content on  GOV.UK"))
    #expect(isSiteSearchBox("What are you looking for?"))
    #expect(!isSiteSearchBox("Search post code, town, county"))
    #expect(!isSiteSearchBox("Email address"))
    #expect(opensSearch("Search"))
    #expect(opensSearch("Show search menu"))
    #expect(!opensSearch("Search for a species"))
    #expect(!opensSearch("Research"))
}

@Test func firstLinkPrefersTheHomepage() {
    let results = [PageLink("KS2 Computing Resources", "raspberrypi.org"), PageLink("Raspberry Pi", "raspberrypi.com", isHome: true), PageLink("Raspberry Pi 5", "shop.com")]
    #expect(resultIndex(0, for: "raspberry pi", in: results) == 1)
    #expect(resultIndex(2, for: "raspberry pi", in: results) == 2)
    // Only when the site is what was searched for.
    #expect(resultIndex(0, for: "cheap lamps", in: [PageLink("Cheap lamps guide", "a.com"), PageLink("Cheap lamps", "lamps.com", isHome: true)]) == 0)
}

@Test func usesTheOnlyBoxBesideASearchButton() {
    #expect(searchBoxIndex(["E.g. robin, starling, blue tit"], hasSearchButton: true) == 0)
    #expect(searchBoxIndex(["E.g. robin, starling, blue tit"], hasSearchButton: false) == nil)
    #expect(searchBoxIndex(["Search post code, town, county"], hasSearchButton: true) == nil)
    #expect(searchBoxIndex(["Your name", "Your message"], hasSearchButton: true) == nil)
    #expect(searchBoxIndex(["Email address", "Search"], hasSearchButton: false) == 1)
}

@Test(arguments: [
    ("In Chrome, open Reddit and search for mechanical keyboards", [Command.open("chrome"), .searchSite("mechanical keyboards", site: "reddit")]),
    ("Open Reddit in Brave and search for keyboards", [.open("brave"), .searchSite("keyboards", site: "reddit")]),
    ("In Brave, open YouTube", [.open("youtube in brave")]),
    ("Open Notes and search Google for cats", [.open("notes"), .searchSite("cats", site: "google")]),
] as [(String, [Command])])
func keepsToTheNamedBrowser(transcript: String, expected: [Command]) {
    #expect(parseSteps(transcript) == expected)
}

@Test func searchesOneSiteThroughGoogle() {
    #expect(opensSearch("Open search panel"))
    #expect(siteSearchURL("cats", site: "google")?.absoluteString == "https://www.google.com/search?q=cats")
    #expect(throughGoogle("dinosaurs", host: "www.nhm.ac.uk") == "site:nhm.ac.uk dinosaurs")
}

@Test func waitsForResultsThatMatchBeforeSettling() {
    let loading = [PageLink("Latest news", ""), PageLink("Visit us", ""), PageLink("Shop", "")]
    #expect(resultIndex(0, for: "dinosaurs", in: loading, strict: true) == nil)
    #expect(resultIndex(0, for: "dinosaurs", in: loading) == 0)
    #expect(resultIndex(0, for: "dinosaurs", in: loading + [PageLink("Why dinosaurs died out", "")], strict: true) == 3)
}

@Test func relatedLinksBeatUnrelatedHeadings() {
    #expect(matchingLinks("dinosaurs", in: [PageLink("Dinosaur facts", ""), PageLink("Shop", "")]) == [0])
    let footer = [PageLink("The Museum at Tring", ""), PageLink("Visit", "")]
    #expect(resultIndex(0, for: "dinosaurs", in: footer) == nil)
    #expect(resultIndex(0, for: nil, in: footer) == 0)
}
