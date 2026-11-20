import Foundation

// A month's ranked season as an App Store in-app event, left as a draft: its text in every store
// language and the same two pictures on each. It never submits; the event goes for review from
// App Store Connect › In-App Events.
//
// The store shows an event on the product page, in search and in Today, which is the easiest
// way for a listing to look alive between versions. The season is a calendar month in UTC on
// the ladder (`Server/src/ranking.ts`), so the event runs from the 1st to the last day, and
// shows from a week before.
//
// Safe to run twice: an event with the month's reference name is reused, and a language or a
// picture already there is left alone.
//
//   season-event <bundle id> <yyyy-mm> <card 1920x1080> <details 1080x1920> [--apply]
let args = CommandLine.arguments
guard args.count >= 5 else { ASC.fail("usage: season-event <bundle id> <yyyy-mm> <card> <details> [--apply]") }
let bundle = args[1], month = args[2]
let card = URL(fileURLWithPath: args[3]), details = URL(fileURLWithPath: args[4])
let apply = args.contains("--apply")

var utc = Calendar(identifier: .gregorian)
utc.timeZone = TimeZone(identifier: "UTC")!
let parts = month.split(separator: "-").compactMap { Int($0) }
guard parts.count == 2, let start = utc.date(from: DateComponents(year: parts[0], month: parts[1], day: 1)),
      let next = utc.date(byAdding: .month, value: 1, to: start) else { ASC.fail("month must be yyyy-mm") }
let iso = ISO8601DateFormatter()
let schedule = (publish: iso.string(from: start.addingTimeInterval(-7 * 86_400)),
                start: iso.string(from: start), end: iso.string(from: next.addingTimeInterval(-60)))

/// The month's name as each language writes it in running text.
func monthName(_ language: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: language)
    formatter.timeZone = utc.timeZone
    formatter.setLocalizedDateFormatFromTemplate("LLLL")
    return formatter.string(from: start)
}

struct Words { let name: String, short: String, long: String }
func english() -> Words {
    let m = monthName("en")
    return Words(name: "\(m) Ranked Season", short: "A fresh month to climb the leagues",
                 long: "Win ranked games against real players all \(m). The higher your league at the end, the bigger the prize.")
}
func french() -> Words {
    let m = monthName("fr")
    // "d'avril", "d'août", "d'octobre"
    let of = "aeiouâéèêîôû".contains(m.first ?? "x") ? "d'\(m)" : "de \(m)"
    return Words(name: "Saison classée \(of)", short: "Un mois neuf pour gravir les ligues",
                 long: "Battez de vrais joueurs en classé tout \(m). Plus votre ligue finale est haute, plus le prix est gros.")
}
func spanish() -> Words {
    let m = monthName("es")
    return Words(name: "Temporada de \(m)", short: "Un mes nuevo para subir de liga",
                 long: "Vence a jugadores reales en clasificatorias todo \(m). Cuanto más alta tu liga al final, mayor el premio.")
}
let italian = monthName("it"), german = monthName("de"), portuguese = monthName("pt-BR")
let words: [String: Words] = [
    "en-US": english(), "en-GB": english(), "en-AU": english(), "en-CA": english(),
    "fr-FR": french(), "fr-CA": french(),
    "it": Words(name: "Stagione di \(italian)", short: "Un mese nuovo per scalare le leghe",
                long: "Batti giocatori veri in classifica per tutto \(italian). Più alta la tua lega a fine mese, più ricco il premio."),
    "es-ES": spanish(), "es-MX": spanish(),
    "de-DE": Words(name: "Ranglisten-Saison \(german)", short: "Ein neuer Monat, um aufzusteigen",
                   long: "Schlag echte Spieler in Ranglistenpartien den ganzen \(german). Je höher deine Liga am Ende, desto größer der Preis."),
    "pt-BR": Words(name: "Temporada de \(portuguese)", short: "Um mês novo para subir de liga",
                   long: "Vença jogadores reais em partidas ranqueadas o mês todo. Quanto mais alta sua liga no fim, maior o prêmio."),
]
for (locale, w) in words where w.name.count > 30 || w.short.count > 50 || w.long.count > 120 {
    ASC.fail("\(locale): too long for an event (name ≤30, short ≤50, long ≤120): \(w)")
}

let app = ASC.app(bundleID: bundle)
let reference = "Ranked season \(month)"
print("\(app.name): '\(reference)' shows \(schedule.publish), runs \(schedule.start) to \(schedule.end)")
for (locale, w) in words.sorted(by: { $0.key < $1.key }) { print("  \(locale): \(w.name) · \(w.short)") }

let existing = ASC.many(ASC.call("GET", "/v1/apps/\(app.id)/appEvents?limit=50"))
    .first { ASC.attributes($0)["referenceName"] as? String == reference }
guard apply else {
    print(existing == nil ? "dry run: nothing created (pass --apply)" : "dry run: the event exists already")
    exit(0)
}

let eventID: String
if let existing {
    eventID = ASC.id(existing)
    print("reusing \(eventID), \(ASC.attributes(existing)["eventState"] ?? "?")")
} else {
    let territories = ASC.many(ASC.call("GET", "/v1/territories?limit=200")).map(ASC.id)
    eventID = ASC.id(ASC.one(ASC.call("POST", "/v1/appEvents", [
        "data": ["type": "appEvents",
                 "attributes": [
                    "referenceName": reference,
                    "badge": "COMPETITION",
                    "purchaseRequirement": "NO_COST_ASSOCIATED",
                    "primaryLocale": "fr-FR",
                    "priority": "NORMAL",
                    "purpose": "APPROPRIATE_FOR_ALL_USERS",
                    "territorySchedules": [["territories": territories, "publishStart": schedule.publish,
                                            "eventStart": schedule.start, "eventEnd": schedule.end]],
                 ],
                 "relationships": ["app": ASC.link("apps", app.id)]],
    ])))
    print("created \(eventID)")
}

/// Sends one picture through the upload operations App Store Connect hands back.
func upload(_ file: URL, type: String, to localization: String) {
    guard let bytes = try? Data(contentsOf: file) else { ASC.fail("could not read \(file.path)") }
    let reservation = ASC.one(ASC.call("POST", "/v1/appEventScreenshots", [
        "data": ["type": "appEventScreenshots",
                 "attributes": ["fileSize": bytes.count, "fileName": file.lastPathComponent, "appEventAssetType": type],
                 "relationships": ["appEventLocalization": ASC.link("appEventLocalizations", localization)]],
    ]))
    let shotID = ASC.id(reservation)
    for operation in ASC.attributes(reservation)["uploadOperations"] as? [[String: Any]] ?? [] {
        guard let address = operation["url"] as? String, let url = URL(string: address),
              let offset = operation["offset"] as? Int, let length = operation["length"] as? Int else {
            ASC.fail("\(file.lastPathComponent): malformed upload operation")
        }
        var request = URLRequest(url: url)
        request.httpMethod = operation["method"] as? String ?? "PUT"
        for header in operation["requestHeaders"] as? [[String: Any]] ?? [] {
            if let name = header["name"] as? String, let value = header["value"] as? String {
                request.setValue(value, forHTTPHeaderField: name)
            }
        }
        request.httpBody = bytes.subdata(in: offset..<(offset + length))
        let (status, _) = ASC.send(request)
        guard (200..<300).contains(status) else { ASC.fail("\(file.lastPathComponent): upload HTTP \(status)") }
    }
    ASC.call("PATCH", "/v1/appEventScreenshots/\(shotID)", [
        "data": ["type": "appEventScreenshots", "id": shotID, "attributes": ["uploaded": true]],
    ])
}

let known = ASC.many(ASC.call("GET", "/v1/appEvents/\(eventID)/localizations?limit=50"))
for (locale, w) in words.sorted(by: { $0.key < $1.key }) {
    let localization: String
    if let found = known.first(where: { ASC.attributes($0)["locale"] as? String == locale }) {
        localization = ASC.id(found)
    } else {
        localization = ASC.id(ASC.one(ASC.call("POST", "/v1/appEventLocalizations", [
            "data": ["type": "appEventLocalizations",
                     "attributes": ["locale": locale, "name": w.name, "shortDescription": w.short,
                                    "longDescription": w.long],
                     "relationships": ["appEvent": ASC.link("appEvents", eventID)]],
        ])))
    }
    let pictures = ASC.many(ASC.call("GET", "/v1/appEventLocalizations/\(localization)/appEventScreenshots?limit=10"))
    let types = Set(pictures.compactMap { ASC.attributes($0)["appEventAssetType"] as? String })
    if !types.contains("EVENT_CARD") { upload(card, type: "EVENT_CARD", to: localization) }
    if !types.contains("EVENT_DETAILS_PAGE") { upload(details, type: "EVENT_DETAILS_PAGE", to: localization) }
    print("  \(locale): ready")
}
print("draft ready: submit it from App Store Connect › In-App Events")
