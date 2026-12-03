import Foundation

// Seeds the Game Center achievements in App Store Connect from the catalogue below.
// Run it with Tools/seed-achievements.sh.
//
// Idempotent: an achievement that already exists is updated rather than duplicated, and
// artwork is only re-uploaded when it is missing or half-uploaded. The ids have to match
// `Achievements.ID` in the app exactly, since GKAchievement.report swallows a mismatch.

// MARK: The catalogue

/// What one language calls a badge. Game Center keeps a set of these per achievement, and
/// shows the player whichever matches their phone.
struct Wording {
    let title: String
    let before: String
    let after: String
}

struct Badge {
    let id: String          // vendorIdentifier, and the PNG's file name
    let reference: String   // internal, never shown to players
    let points: Int
    let words: [String: Wording]   // locale → what it says
}

/// The six languages the app speaks. Latin American Spanish reads the Spanish wording;
/// Game Center falls back to the language for en-GB, en-AU, en-CA and fr-CA.
let locales = ["en-US", "fr-FR", "it", "es-ES", "es-MX", "de-DE", "pt-BR"]
let sameWords = ["es-MX": "es-ES"]

let catalogue: [Badge] = [
    Badge(id: "first_scopa", reference: "First Scopa", points: 5, words: [
        "en-US": Wording(title: "Scopa!",
                         before: "Sweep the table clean for the first time.",
                         after: "You swept the table clean."),
        "fr-FR": Wording(title: "Scopa !",
                         before: "Balayez la table pour la première fois.",
                         after: "Vous avez balayé la table."),
        "it": Wording(title: "Scopa!",
                      before: "Fai scopa per la prima volta.",
                      after: "Hai spazzato il tavolo."),
        "es-ES": Wording(title: "¡Scopa!",
                            before: "Barre la mesa por primera vez.",
                            after: "Barriste la mesa."),
        "de-DE": Wording(title: "Scopa!",
                            before: "Räum den Tisch zum ersten Mal ab.",
                            after: "Du hast den Tisch abgeräumt."),
        "pt-BR": Wording(title: "Scopa!",
                            before: "Limpe a mesa pela primeira vez.",
                            after: "Você limpou a mesa."),
    ]),
    Badge(id: "scope_50", reference: "Fifty Scope", points: 50, words: [
        "en-US": Wording(title: "The Broom",
                         before: "Sweep the table 50 times.",
                         after: "Fifty tables swept clean."),
        "fr-FR": Wording(title: "Le Balai",
                         before: "Balayez la table 50 fois.",
                         after: "Cinquante tables balayées."),
        "it": Wording(title: "La Scopa",
                      before: "Fai scopa 50 volte.",
                      after: "Cinquanta tavoli spazzati."),
        "es-ES": Wording(title: "La Escoba",
                            before: "Barre la mesa 50 veces.",
                            after: "Cincuenta mesas barridas."),
        "de-DE": Wording(title: "Der Besen",
                            before: "Räum den Tisch 50-mal ab.",
                            after: "Fünfzig Tische abgeräumt."),
        "pt-BR": Wording(title: "A Vassoura",
                            before: "Limpe a mesa 50 vezes.",
                            after: "Cinquenta mesas limpas."),
    ]),
    Badge(id: "first_settebello", reference: "First Settebello", points: 5, words: [
        "en-US": Wording(title: "Settebello",
                         before: "Take the seven of coins.",
                         after: "The seven of coins was yours."),
        "fr-FR": Wording(title: "Settebello",
                         before: "Prenez le sept de deniers.",
                         after: "Le sept de deniers était à vous."),
        "it": Wording(title: "Settebello",
                      before: "Prendi il sette di denari.",
                      after: "Il sette di denari era tuo."),
        "es-ES": Wording(title: "Settebello",
                            before: "Llévate el siete de oros.",
                            after: "El siete de oros fue tuyo."),
        "de-DE": Wording(title: "Settebello",
                            before: "Nimm die Münz-Sieben.",
                            after: "Die Münz-Sieben gehörte dir."),
        "pt-BR": Wording(title: "Settebello",
                            before: "Leve o sete de ouros.",
                            after: "O sete de ouros foi seu."),
    ]),
    Badge(id: "settebello_25", reference: "Twenty-Five Settebelli", points: 50, words: [
        "en-US": Wording(title: "Coin Collector",
                         before: "Take the seven of coins 25 times.",
                         after: "Twenty-five sevens of coins."),
        "fr-FR": Wording(title: "Amasseur de deniers",
                         before: "Prenez le sept de deniers 25 fois.",
                         after: "Vingt-cinq sept de deniers."),
        "it": Wording(title: "Collezionista di denari",
                      before: "Prendi il sette di denari 25 volte.",
                      after: "Venticinque sette di denari."),
        "es-ES": Wording(title: "Coleccionista de oros",
                            before: "Llévate el siete de oros 25 veces.",
                            after: "Veinticinco sietes de oros."),
        "de-DE": Wording(title: "Münzsammler",
                            before: "Nimm die Münz-Sieben 25-mal.",
                            after: "Fünfundzwanzigmal die Münz-Sieben."),
        "pt-BR": Wording(title: "Colecionador de ouros",
                            before: "Leve o sete de ouros 25 vezes.",
                            after: "Vinte e cinco setes de ouros."),
    ]),
    Badge(id: "first_cappotto", reference: "First Cappotto", points: 25, words: [
        "en-US": Wording(title: "Cappotto",
                         before: "Win all four scoring categories in one round.",
                         after: "All four categories, one round."),
        "fr-FR": Wording(title: "Cappotto",
                         before: "Gagnez les quatre catégories en une manche.",
                         after: "Les quatre catégories, en une manche."),
        "it": Wording(title: "Cappotto",
                      before: "Vinci tutte e quattro le categorie in una mano.",
                      after: "Tutte e quattro le categorie, in una mano."),
        "es-ES": Wording(title: "Cappotto",
                            before: "Gana las cuatro categorías de puntos en una ronda.",
                            after: "Las cuatro categorías en una ronda."),
        "de-DE": Wording(title: "Cappotto",
                            before: "Gewinne alle vier Wertungen in einer Runde.",
                            after: "Alle vier Wertungen in einer Runde."),
        "pt-BR": Wording(title: "Cappotto",
                            before: "Vença as quatro categorias de pontos em uma rodada.",
                            after: "As quatro categorias em uma rodada."),
    ]),
    Badge(id: "first_win", reference: "First Win", points: 5, words: [
        "en-US": Wording(title: "First Blood",
                         before: "Win your first game.",
                         after: "Your first game won."),
        "fr-FR": Wording(title: "La première victoire",
                         before: "Gagnez votre première partie.",
                         after: "Votre première partie gagnée."),
        "it": Wording(title: "La prima vittoria",
                      before: "Vinci la tua prima partita.",
                      after: "La tua prima partita vinta."),
        "es-ES": Wording(title: "La primera victoria",
                            before: "Gana tu primera partida.",
                            after: "Tu primera partida ganada."),
        "de-DE": Wording(title: "Der erste Sieg",
                            before: "Gewinne deine erste Partie.",
                            after: "Deine erste Partie gewonnen."),
        "pt-BR": Wording(title: "A primeira vitória",
                            before: "Vença sua primeira partida.",
                            after: "Sua primeira partida vencida."),
    ]),
    Badge(id: "wins_25", reference: "Twenty-Five Wins", points: 50, words: [
        "en-US": Wording(title: "Regular",
                         before: "Win 25 games.",
                         after: "Twenty-five games won."),
        "fr-FR": Wording(title: "Habitué",
                         before: "Gagnez 25 parties.",
                         after: "Vingt-cinq parties gagnées."),
        "it": Wording(title: "Uno di casa",
                      before: "Vinci 25 partite.",
                      after: "Venticinque partite vinte."),
        "es-ES": Wording(title: "De la casa",
                            before: "Gana 25 partidas.",
                            after: "Veinticinco partidas ganadas."),
        "de-DE": Wording(title: "Stammgast",
                            before: "Gewinne 25 Partien.",
                            after: "Fünfundzwanzig Partien gewonnen."),
        "pt-BR": Wording(title: "Da casa",
                            before: "Vença 25 partidas.",
                            after: "Vinte e cinco partidas vencidas."),
    ]),
    Badge(id: "wins_100", reference: "One Hundred Wins", points: 100, words: [
        "en-US": Wording(title: "Maestro",
                         before: "Win 100 games.",
                         after: "One hundred games won."),
        "fr-FR": Wording(title: "Maestro",
                         before: "Gagnez 100 parties.",
                         after: "Cent parties gagnées."),
        "it": Wording(title: "Maestro",
                      before: "Vinci 100 partite.",
                      after: "Cento partite vinte."),
        "es-ES": Wording(title: "Maestro",
                            before: "Gana 100 partidas.",
                            after: "Cien partidas ganadas."),
        "de-DE": Wording(title: "Maestro",
                            before: "Gewinne 100 Partien.",
                            after: "Hundert Partien gewonnen."),
        "pt-BR": Wording(title: "Maestro",
                            before: "Vença 100 partidas.",
                            after: "Cem partidas vencidas."),
    ]),
    Badge(id: "first_daily", reference: "First Daily Deal", points: 5, words: [
        "en-US": Wording(title: "The Daily",
                         before: "Play your first daily deal.",
                         after: "Your first daily deal played."),
        "fr-FR": Wording(title: "La donne du jour",
                         before: "Jouez votre première donne du jour.",
                         after: "Votre première donne du jour jouée."),
        "it": Wording(title: "La smazzata del giorno",
                      before: "Gioca la tua prima smazzata del giorno.",
                      after: "La tua prima smazzata del giorno giocata."),
        "es-ES": Wording(title: "El reparto del día",
                            before: "Juega tu primer reparto del día.",
                            after: "Tu primer reparto del día, jugado."),
        "de-DE": Wording(title: "Die Karten des Tages",
                            before: "Spiel zum ersten Mal die Karten des Tages.",
                            after: "Die Karten des Tages zum ersten Mal gespielt."),
        "pt-BR": Wording(title: "As cartas do dia",
                            before: "Jogue as cartas do dia pela primeira vez.",
                            after: "As cartas do dia, jogadas pela primeira vez."),
    ]),
    Badge(id: "daily_streak_7", reference: "Seven Day Streak", points: 50, words: [
        "en-US": Wording(title: "Seven Days",
                         before: "Play the daily deal seven days running.",
                         after: "Seven days without missing one."),
        "fr-FR": Wording(title: "Sept jours",
                         before: "Jouez la donne du jour sept jours de suite.",
                         after: "Sept jours sans en manquer une."),
        "it": Wording(title: "Sette giorni",
                      before: "Gioca la smazzata del giorno per sette giorni di fila.",
                      after: "Sette giorni senza saltarne una."),
        "es-ES": Wording(title: "Siete días",
                            before: "Juega el reparto del día siete días seguidos.",
                            after: "Siete días sin faltar ninguno."),
        "de-DE": Wording(title: "Sieben Tage",
                            before: "Spiel die Karten des Tages sieben Tage in Folge.",
                            after: "Sieben Tage, keinen verpasst."),
        "pt-BR": Wording(title: "Sete dias",
                            before: "Jogue as cartas do dia sete dias seguidos.",
                            after: "Sete dias sem perder nenhum."),
    ]),
    Badge(id: "daily_streak_30", reference: "Thirty Day Streak", points: 100, words: [
        "en-US": Wording(title: "Thirty Days",
                         before: "Play the daily deal thirty days running.",
                         after: "Thirty days without missing one."),
        "fr-FR": Wording(title: "Trente jours",
                         before: "Jouez la donne du jour trente jours de suite.",
                         after: "Trente jours sans en manquer une."),
        "it": Wording(title: "Trenta giorni",
                      before: "Gioca la smazzata del giorno per trenta giorni di fila.",
                      after: "Trenta giorni senza saltarne una."),
        "es-ES": Wording(title: "Treinta días",
                            before: "Juega el reparto del día treinta días seguidos.",
                            after: "Treinta días sin faltar ninguno."),
        "de-DE": Wording(title: "Dreißig Tage",
                            before: "Spiel die Karten des Tages dreißig Tage in Folge.",
                            after: "Dreißig Tage, keinen verpasst."),
        "pt-BR": Wording(title: "Trinta dias",
                            before: "Jogue as cartas do dia trinta dias seguidos.",
                            after: "Trinta dias sem perder nenhum."),
    ]),
    Badge(id: "first_online_win", reference: "First Online Win", points: 25, words: [
        "en-US": Wording(title: "Away Win",
                         before: "Win a game online.",
                         after: "Won against a real opponent."),
        "fr-FR": Wording(title: "Victoire à l'extérieur",
                         before: "Gagnez une partie en ligne.",
                         after: "Gagnée contre un vrai adversaire."),
        "it": Wording(title: "Vittoria in trasferta",
                      before: "Vinci una partita online.",
                      after: "Vinta contro un avversario vero."),
        "es-ES": Wording(title: "Victoria fuera de casa",
                            before: "Gana una partida en línea.",
                            after: "Le ganaste a un rival de verdad."),
        "de-DE": Wording(title: "Auswärtssieg",
                            before: "Gewinne eine Partie online.",
                            after: "Gegen einen echten Gegner gewonnen."),
        "pt-BR": Wording(title: "Vitória fora de casa",
                            before: "Vença uma partida online.",
                            after: "Venceu um adversário de verdade."),
    ]),
    Badge(id: "tre_sette", reference: "Three Sevens", points: 25, words: [
        "en-US": Wording(title: "Tre Sette",
                         before: "Hold three sevens in your hand at once.",
                         after: "Three sevens in one hand."),
        "fr-FR": Wording(title: "Tre Sette",
                         before: "Ayez trois sept en main en même temps.",
                         after: "Trois sept dans la même main."),
        "it": Wording(title: "Tre Sette",
                      before: "Tieni in mano tre sette insieme.",
                      after: "Tre sette in una mano sola."),
        "es-ES": Wording(title: "Tre Sette",
                            before: "Ten tres sietes en la mano a la vez.",
                            after: "Tres sietes en una sola mano."),
        "de-DE": Wording(title: "Tre Sette",
                            before: "Halte drei Siebenen zugleich auf der Hand.",
                            after: "Drei Siebenen auf einer Hand."),
        "pt-BR": Wording(title: "Tre Sette",
                            before: "Tenha três setes na mão ao mesmo tempo.",
                            after: "Três setes em uma só mão."),
    ]),
]

// MARK: Setup

let arguments = CommandLine.arguments
// --check: every badge says something in every language, within Game Center's limits.
for badge in catalogue {
    for locale in locales {
        guard let words = badge.words[locale] ?? sameWords[locale].flatMap({ badge.words[$0] }) else {
            ASC.fail("\(badge.id) says nothing in \(locale)")
        }
        if words.title.count > 30 || words.before.count > 200 || words.after.count > 200 {
            ASC.fail("\(badge.id) \(locale) is over Game Center's limits")
        }
    }
}
if arguments.contains("--check") {
    print("\(catalogue.count) achievements in \(locales.count) languages, nothing sent")
    exit(0)
}
guard arguments.count == 3 else {
    ASC.fail("usage: seed-achievements <bundle id> <artwork directory> | --check")
}
let bundleID = arguments[1]
let artwork = URL(fileURLWithPath: arguments[2], isDirectory: true)

// MARK: Artwork

/// Puts the badge's PNG on one localization. Every language carries its own copy of the
/// image — App Store Connect will not accept a localization without a complete one.
///
/// An image that never finished uploading is deleted and sent again, since a half-uploaded
/// one blocks the localization just as a missing one does.
func placeArtwork(_ bytes: Data, named fileName: String, on localizationID: String) {
    let current = ASC.one(ASC.call("GET", "/v2/gameCenterAchievementLocalizations/\(localizationID)/image"))
    if !ASC.id(current).isEmpty {
        let state = (ASC.attributes(current)["assetDeliveryState"] as? [String: Any])?["state"] as? String
        if state == "COMPLETE" {
            print("      artwork already uploaded")
            return
        }
        ASC.call("DELETE", "/v1/gameCenterAchievementImages/\(ASC.id(current))")
    }

    let reservation = ASC.one(ASC.call("POST", "/v1/gameCenterAchievementImages", [
        "data": ["type": "gameCenterAchievementImages",
                 "attributes": ["fileSize": bytes.count, "fileName": fileName],
                 "relationships": ["gameCenterAchievementLocalization":
                                    ASC.link("gameCenterAchievementLocalizations", localizationID)]],
    ]))
    let imageID = ASC.id(reservation)
    let operations = ASC.attributes(reservation)["uploadOperations"] as? [[String: Any]] ?? []
    for operation in operations {
        guard let address = operation["url"] as? String, let url = URL(string: address),
              let offset = operation["offset"] as? Int, let length = operation["length"] as? Int else {
            ASC.fail("\(fileName): malformed upload operation")
        }
        var upload = URLRequest(url: url)
        upload.httpMethod = operation["method"] as? String ?? "PUT"
        for header in operation["requestHeaders"] as? [[String: Any]] ?? [] {
            if let name = header["name"] as? String, let value = header["value"] as? String {
                upload.setValue(value, forHTTPHeaderField: name)
            }
        }
        upload.httpBody = bytes.subdata(in: offset..<(offset + length))
        let (status, _) = ASC.send(upload)
        guard (200..<300).contains(status) else { ASC.fail("\(fileName): upload returned HTTP \(status)") }
    }
    ASC.call("PATCH", "/v1/gameCenterAchievementImages/\(imageID)",
        ["data": ["type": "gameCenterAchievementImages", "id": imageID,
                  "attributes": ["uploaded": true]]])
    print("      artwork uploaded (\(bytes.count) bytes)")
}

// MARK: The app

let app = ASC.app(bundleID: bundleID)
print("\(app.name) (\(bundleID))")

let detailID = ASC.id(ASC.one(ASC.call("GET", "/v1/apps/\(app.id)/gameCenterDetail")))
guard !detailID.isEmpty else { ASC.fail("Game Center is not enabled for this app") }

var existing: [String: String] = [:]   // vendorIdentifier → achievement id
for achievement in ASC.many(ASC.call("GET", "/v1/gameCenterDetails/\(detailID)/gameCenterAchievements?limit=200")) {
    if let vendor = ASC.attributes(achievement)["vendorIdentifier"] as? String {
        existing[vendor] = ASC.id(achievement)
    }
}

// MARK: The pass

for badge in catalogue {
    let picture = artwork.appendingPathComponent("\(badge.id).png")
    guard let bytes = try? Data(contentsOf: picture) else { ASC.fail("no artwork at \(picture.path)") }

    // The achievement itself. Hidden is `showBeforeEarned` inverted: showing it before it
    // is earned is what "Hidden: No" means in the web form.
    let settings: [String: Any] = ["referenceName": badge.reference, "points": badge.points,
                                   "showBeforeEarned": true, "repeatable": false]
    let achievementID: String
    if let known = existing[badge.id] {
        achievementID = known
        ASC.call("PATCH", "/v1/gameCenterAchievements/\(known)",
            ["data": ["type": "gameCenterAchievements", "id": known, "attributes": settings]])
        print("  \(badge.id): updated")
    } else {
        var create = settings
        create["vendorIdentifier"] = badge.id
        let made = ASC.one(ASC.call("POST", "/v1/gameCenterAchievements", [
            "data": ["type": "gameCenterAchievements", "attributes": create,
                     "relationships": ["gameCenterDetail": ASC.link("gameCenterDetails", detailID)]],
        ]))
        achievementID = ASC.id(made)
        print("  \(badge.id): created")
    }

    // Localizations hang off a version rather than the achievement: the editable one is
    // whichever version is still being prepared.
    let versions = ASC.many(ASC.call("GET", "/v2/gameCenterAchievements/\(achievementID)/versions"))
    guard let version = versions.first(where: { ASC.attributes($0)["state"] as? String == "PREPARE_FOR_SUBMISSION" })
        ?? versions.last else { ASC.fail("\(badge.id) has no editable version") }
    let versionID = ASC.id(version)
    let localizations = ASC.many(ASC.call("GET", "/v2/gameCenterAchievementVersions/\(versionID)/localizations"))

    for locale in locales {
        guard let words = badge.words[locale] ?? sameWords[locale].flatMap({ badge.words[$0] }) else {
            ASC.fail("\(badge.id) says nothing in \(locale)")
        }
        let text: [String: Any] = ["locale": locale, "name": words.title,
                                   "beforeEarnedDescription": words.before,
                                   "afterEarnedDescription": words.after]
        let localizationID: String
        if let known = localizations.first(where: { ASC.attributes($0)["locale"] as? String == locale }) {
            localizationID = ASC.id(known)
            // `locale` is fixed at creation, so an update sends only the words.
            var revision = text
            revision["locale"] = nil
            ASC.call("PATCH", "/v2/gameCenterAchievementLocalizations/\(localizationID)",
                ["data": ["type": "gameCenterAchievementLocalizations", "id": localizationID,
                          "attributes": revision]])
            print("    \(locale): updated")
        } else {
            let made = ASC.one(ASC.call("POST", "/v2/gameCenterAchievementLocalizations", [
                "data": ["type": "gameCenterAchievementLocalizations", "attributes": text,
                         "relationships": ["version": ASC.link("gameCenterAchievementVersions", versionID)]],
            ]))
            localizationID = ASC.id(made)
            print("    \(locale): added")
        }
        placeArtwork(bytes, named: "\(badge.id).png", on: localizationID)
    }
}

print("done — \(catalogue.count) achievements in \(locales.count) languages, "
      + "\(catalogue.reduce(0) { $0 + $1.points }) points")
