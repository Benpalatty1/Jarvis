import Foundation

/// Where a site's own search lives. Spoken words replace the {}.
private let siteSearches = [
    "autotrader": "https://www.autotrader.co.uk/car-search?{}",
    "amazon": "https://www.amazon.co.uk/s?k={}",
    "ebay": "https://www.ebay.co.uk/sch/i.html?_nkw={}",
    "gumtree": "https://www.gumtree.com/search?q={}",
    "vinted": "https://www.vinted.co.uk/catalog?search_text={}",
    "johnlewis": "https://www.johnlewis.com/search?search-term={}",
    "wikipedia": "https://en.wikipedia.org/w/index.php?search={}",
    "reddit": "https://www.reddit.com/search/?q={}",
    "googlemaps": "https://www.google.com/maps/search/?api=1&query={}",
    "github": "https://github.com/search?q={}",
    "bbc": "https://www.bbc.co.uk/search?q={}",
    "netflix": "https://www.netflix.com/search?q={}",
    "tiktok": "https://www.tiktok.com/search?q={}",
    "twitch": "https://www.twitch.tv/search?term={}",
    "google": "https://www.google.com/search?q={}",
    "youtube": "https://www.youtube.com/results?search_query={}",
]

public func isSearchable(_ site: String) -> Bool { siteSearches[siteKey(site)] != nil }

/// The results page for a search inside a known site.
public func siteSearchURL(_ query: String, site: String) -> URL? {
    guard let template = siteSearches[siteKey(site)] else { return nil }
    let value = siteKey(site) == "autotrader" ? carQuery(query) : encoded(query)
    return URL(string: template.replacingOccurrences(of: "{}", with: value))
}

/// Words that make Google search only one site, for when its own search can't be reached.
public func throughGoogle(_ query: String, host: String) -> String {
    "site:" + host.replacing(#/^www\./#, with: "") + " " + query
}

/// The known site a page belongs to.
public func searchableSite(at page: URL) -> String? {
    guard let host = page.host() else { return nil }
    func domain(_ host: String) -> String { host.replacing(#/^(www|en|m)\./#, with: "") }
    if domain(host) == "google.com" { return nil }
    return siteSearches.first { URL(string: $0.value.replacingOccurrences(of: "{}", with: ""))?.host().map(domain) == domain(host) }?.key
}

private func siteKey(_ spoken: String) -> String {
    spoken.lowercased().replacing(#/\.(com|co\.uk|org|tv)$/#, with: "").filter { $0.isLetter || $0.isNumber }
}

private func encoded(_ text: String) -> String {
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-._~")
    return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
}

// MARK: Cars

private let makes = [
    "alfa romeo": "Alfa Romeo", "aston martin": "Aston Martin", "land rover": "Land Rover", "range rover": "Land Rover",
    "mercedes benz": "Mercedes-Benz", "mercedes": "Mercedes-Benz", "merc": "Mercedes-Benz", "volkswagen": "Volkswagen", "vw": "Volkswagen",
    "bmw": "BMW", "audi": "Audi", "ford": "Ford", "vauxhall": "Vauxhall", "toyota": "Toyota", "honda": "Honda", "nissan": "Nissan",
    "kia": "Kia", "hyundai": "Hyundai", "tesla": "Tesla", "mini": "MINI", "fiat": "Fiat", "peugeot": "Peugeot", "renault": "Renault",
    "citroen": "Citroen", "citroën": "Citroen", "skoda": "Skoda", "seat": "SEAT", "cupra": "CUPRA", "volvo": "Volvo", "jaguar": "Jaguar",
    "porsche": "Porsche", "lexus": "Lexus", "mazda": "Mazda", "suzuki": "Suzuki", "mitsubishi": "Mitsubishi", "subaru": "Subaru",
    "bentley": "Bentley", "ferrari": "Ferrari", "lamborghini": "Lamborghini", "maserati": "Maserati", "jeep": "Jeep", "dacia": "Dacia",
    "smart": "Smart", "mg": "MG", "polestar": "Polestar", "byd": "BYD",
]
/// Popular models as Auto Trader spells them. Anything else is searched as a keyword, so it still finds cars.
private let models: [String: [String]] = [
    "BMW": (1...8).map { "\($0) Series" } + ["X1", "X2", "X3", "X4", "X5", "X6", "X7", "M2", "M3", "M4", "M5", "Z4", "i3", "i4", "i8", "iX"],
    "Mercedes-Benz": ["A Class", "B Class", "C Class", "E Class", "G Class", "S Class", "CLA", "GLA", "GLC", "GLE"],
    "Audi": ["A1", "A3", "A4", "A5", "A6", "A7", "A8", "Q2", "Q3", "Q5", "Q7", "Q8", "TT", "R8", "S3", "RS3", "RS6"],
    "Volkswagen": ["Golf", "Polo", "Passat", "Tiguan", "T-Roc", "T-Cross", "up!", "Scirocco", "Touareg"],
    "Ford": ["Fiesta", "Focus", "Mustang", "Kuga", "Puma", "Mondeo", "EcoSport"],
    "Vauxhall": ["Corsa", "Astra", "Mokka", "Insignia"], "Toyota": ["Yaris", "Corolla", "Aygo", "RAV4", "Prius"],
    "Honda": ["Civic", "Jazz", "CR-V"], "Nissan": ["Qashqai", "Juke", "Micra", "Leaf"], "Kia": ["Sportage", "Picanto", "Ceed", "Niro"],
    "Hyundai": ["i10", "i20", "i30", "TUCSON"], "Tesla": ["Model 3", "Model S", "Model X", "Model Y"], "Fiat": ["500", "Panda"],
    "SEAT": ["Ibiza", "Leon", "Ateca"], "Skoda": ["Octavia", "Fabia", "Superb", "Kodiaq"], "Porsche": ["911", "Cayenne", "Macan", "Taycan", "Panamera"],
    "Land Rover": ["Range Rover", "Range Rover Sport", "Range Rover Evoque", "Defender", "Discovery"], "Peugeot": ["208", "308", "2008", "3008"],
    "Renault": ["Clio", "Megane", "Captur"],
]

private struct CarSearch { var make: String?, model: String?, filters: [(String, String)], rest: String }

/// True when the words name a car make, so "open Auto Trader, click BMW" is a search rather than a button.
public func namesCarMake(_ text: String) -> Bool { readCar(text).make != nil }

private func carQuery(_ text: String) -> String {
    let car = readCar(text)
    var parts: [(String, String)] = []
    if let make = car.make { parts.append(("make", make)) }
    if let model = car.model { parts.append(("model", model)) }
    if car.model == nil, !car.rest.isEmpty { parts.append(("keywords", car.rest)) }
    return (parts + car.filters).map { "\($0.0)=\(encoded($0.1))" }.joined(separator: "&")
}

private func readCar(_ spoken: String) -> CarSearch {
    var text = " " + digits(in: spoken.lowercased().replacing(#/[£,?]/#, with: "").replacingOccurrences(of: "-", with: " ")) + " "
    // "BMW Z4" is often heard as "BMWZ for".
    text = text.replacing(#/ bmw ?z (?:for|four|4) /#, with: " bmw z4 ")
    var price: String?, year: String?, miles: String?, gearbox: String?, fuel: String?

    func amount(_ number: Substring, _ unit: Substring?) -> String? {
        guard let value = Double(number) else { return nil }
        let thousands = unit.map { ["k", "grand", "thousand"].contains($0.trimmingCharacters(in: .whitespaces)) } ?? false
        return String(Int(value * (thousands ? 1000 : 1)))
    }
    let most = #/ (?:with )?(?:under|below|less than|up to|max|maximum|for under|no more than|fewer than) (\d+(?:\.\d+)?)( ?k| grand| thousand)?( pounds| quid| miles)?(?= )/#
    for match in text.matches(of: most) {
        guard let value = amount(match.1, match.2) else { continue }
        if match.3 == " miles" { miles = value } else { price = value }
    }
    text = text.replacing(most, with: "")
    let newer = #/ (?:from|after|since|newer than|at least) (20\d\d|19\d\d)( or newer| onwards)?(?= )| (20\d\d|19\d\d)(?: or newer| onwards)(?= )/#
    if let match = text.firstMatch(of: newer) { year = (match.1 ?? match.3).map(String.init) }
    text = text.replacing(newer, with: "")
    for (word, value) in [("automatic", "Automatic"), ("manual", "Manual")] where text.contains(" \(word) ") {
        gearbox = value
        text = text.replacingOccurrences(of: " \(word) ", with: " ")
    }
    for (word, value) in [("diesel", "Diesel"), ("petrol", "Petrol"), ("electric", "Electric")] where text.contains(" \(word) ") {
        fuel = value
        text = text.replacingOccurrences(of: " \(word) ", with: " ")
    }

    var make: String?, model: String?
    if let name = makes.keys.sorted(by: { $0.count > $1.count }).first(where: { text.contains(" \($0) ") }) {
        make = makes[name]
        // "Range Rover" is a model as well as how people say the make.
        if name != "range rover" { text = text.replacingOccurrences(of: " \(name) ", with: " ") }
    }
    func key(_ name: String) -> String { name.lowercased().filter { $0.isLetter || $0.isNumber } }
    let named = text.split(separator: " ").map(String.init)
    for name in (models[make ?? ""] ?? []).sorted(by: { $0.count > $1.count }) where model == nil {
        // Compare whole words, so "3 series" and "3series" both match but "m340i" isn't "M3".
        for length in 1...3 where named.count >= length {
            if (0...(named.count - length)).contains(where: { key(named[$0..<($0 + length)].joined()) == key(name) }) { model = name }
        }
    }
    let filler: Set<String> = ["a", "an", "the", "and", "then", "with", "for", "in", "that", "is", "of", "model", "make", "car", "cars",
                               "used", "some", "me", "click", "select", "choose", "search", "it", "on", "specific", "specifically"]
    let rest = named.filter { !filler.contains($0) }.joined(separator: " ")
    let filters = [("price-to", price), ("year-from", year), ("maximum-mileage", miles), ("transmission", gearbox), ("fuel-type", fuel)]
    return CarSearch(make: make, model: model, filters: filters.compactMap { name, value in value.map { (name, $0) } }, rest: rest)
}

public func directionsURL(to place: String) -> URL {
    URL(string: "https://www.google.com/maps/dir/?api=1&destination=" + encoded(place))!
}
