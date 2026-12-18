import Foundation

// Pushes the App Store listing in Tools/StoreMetadata/copy.swift to App Store Connect:
// categories, the name, subtitle and privacy policy on the app record, and the
// description, keywords, promotional text, support and marketing URLs on the version being
// prepared.
// Run it with Tools/push-metadata.sh.
//
// Idempotent, like the achievement seeder: a locale that is already there is updated, one
// that is missing is added. It never submits anything for review.

let arguments = Array(CommandLine.arguments.dropFirst())
let checking = arguments.contains("--check")
guard checking || arguments.count == 1 else { ASC.fail("usage: push-metadata <bundle id> | --check") }
let bundleID = arguments.first { !$0.hasPrefix("--") } ?? ""
let supportURL = ASC.environment["SCOPA_SUPPORT_URL"] ?? defaultSupportURL

// Checked before the first call: Apple refuses an over-long field only once the locales
// before it have already gone through.
for listing in listings {
    let limits = [("name", listing.name, 30), ("subtitle", listing.subtitle, 30),
                  ("keywords", listing.keywords, 100), ("promotional text", listing.promotional, 170),
                  ("description", listing.description, 4000)]
    for (field, value, limit) in limits where value.count > limit {
        ASC.fail("\(listing.locale) \(field) is \(value.count) characters, over \(limit)")
    }
    for (field, value) in [("name", listing.name), ("subtitle", listing.subtitle),
                           ("keywords", listing.keywords), ("description", listing.description)] where value.isEmpty {
        ASC.fail("\(listing.locale) \(field) is empty")
    }
}
if Set(listings.map(\.locale)).count != listings.count { ASC.fail("a locale is listed twice") }

// What search makes of the keywords: a word already in the name or subtitle is a wasted slot,
// and Apple asks for no "app", no "free" and no space after a comma.
func words(_ text: String) -> [String] {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
}
let banned: Set<String> = ["app", "apps", "free", "gratis", "gratuit", "gratuito", "kostenlos", "gratuita"]
for listing in listings {
    if listing.keywords.contains(", ") || listing.keywords.hasPrefix(" ") || listing.keywords.hasSuffix(" ") {
        ASC.fail("\(listing.locale) keywords: no spaces around the commas")
    }
    let keywordWords = words(listing.keywords)
    if let word = keywordWords.first(where: banned.contains) {
        ASC.fail("\(listing.locale) keywords: \"\(word)\" is not allowed")
    }
    let shown = Set(words(listing.name + " " + listing.subtitle))
    let wasted = keywordWords.filter { word in
        shown.contains(word) || shown.contains(word + "s") || (word.hasSuffix("s") && shown.contains(String(word.dropLast())))
    }
    let repeated = Dictionary(grouping: listing.keywords.split(separator: ","), by: { $0.lowercased() }).filter { $0.value.count > 1 }.keys
    let notes = (wasted.isEmpty ? [] : ["already in the name or subtitle: \(wasted.joined(separator: ", "))"])
        + (repeated.isEmpty ? [] : ["listed twice: \(repeated.joined(separator: ", "))"])
    if checking {
        print("\(listing.locale): name \(listing.name.count)/30, subtitle \(listing.subtitle.count)/30, "
              + "keywords \(listing.keywords.count)/100, promo \(listing.promotional.count)/170, "
              + "description \(listing.description.count)/4000"
              + (notes.isEmpty ? "" : "\n  warning: " + notes.joined(separator: "; ")))
    }
}
if checking {
    print("\(listings.count) locales within Apple's limits")
    exit(0)
}

let app = ASC.app(bundleID: bundleID)
print("\(app.name) (\(bundleID))")

// MARK: The app record

let infos = ASC.many(ASC.call("GET", "/v1/apps/\(app.id)/appInfos"))
guard let info = infos.first(where: { ASC.attributes($0)["state"] as? String == "PREPARE_FOR_SUBMISSION" })
    ?? infos.first else { ASC.fail("no editable app info") }
let infoID = ASC.id(info)

ASC.call("PATCH", "/v1/appInfos/\(infoID)", [
    "data": ["type": "appInfos", "id": infoID, "relationships": [
        "primaryCategory": ASC.link("appCategories", "GAMES"),
        "primarySubcategoryOne": ASC.link("appCategories", "GAMES_CARD"),
        "primarySubcategoryTwo": ASC.link("appCategories", "GAMES_BOARD"),
    ]],
])
print("  categories: Games / Card / Board")

let infoLocalizations = ASC.many(ASC.call("GET", "/v1/appInfos/\(infoID)/appInfoLocalizations"))
for listing in listings {
    let fields: [String: Any] = ["name": listing.name, "subtitle": listing.subtitle,
                                 "privacyPolicyUrl": privacyURL]
    if let known = infoLocalizations.first(where: { ASC.attributes($0)["locale"] as? String == listing.locale }) {
        ASC.call("PATCH", "/v1/appInfoLocalizations/\(ASC.id(known))", [
            "data": ["type": "appInfoLocalizations", "id": ASC.id(known), "attributes": fields],
        ])
        print("  \(listing.locale): name and subtitle updated")
    } else {
        var create = fields
        create["locale"] = listing.locale
        ASC.call("POST", "/v1/appInfoLocalizations", [
            "data": ["type": "appInfoLocalizations", "attributes": create,
                     "relationships": ["appInfo": ASC.link("appInfos", infoID)]],
        ])
        print("  \(listing.locale): added")
    }
}

// MARK: The age rating

// Answered against what the app contains. Simulated gambling is None because the wager
// tables are switched off (`LobbyView.offersWagers`): Apple will not review a gambling
// rating from an individual account (2.3.6, September 2026). Turn them back on and this
// goes back to INFREQUENT_OR_MILD. Card packs have random contents, which is a loot box
// whether or not denari can be bought.
let declaration: [String: Any] = [
    "alcoholTobaccoOrDrugUseOrReferences": "NONE",
    "contests": "NONE",
    "gamblingSimulated": "NONE",
    "gambling": false,
    "gunsOrOtherWeapons": "NONE",
    "horrorOrFearThemes": "NONE",
    "matureOrSuggestiveThemes": "NONE",
    "medicalOrTreatmentInformation": "NONE",
    "profanityOrCrudeHumor": "NONE",
    "sexualContentGraphicAndNudity": "NONE",
    "sexualContentOrNudity": "NONE",
    "violenceCartoonOrFantasy": "NONE",
    "violenceRealistic": "NONE",
    "violenceRealisticProlongedGraphicOrSadistic": "NONE",
    // No chat and no free text reaches another player: reactions are a fixed set, and the
    // only thing you type is the name over your own seat.
    "messagingAndChat": false,
    "userGeneratedContent": false,
    // No feed, profile or follow: other players are a Game Center name at a table, and a
    // postcard leaves through the system's share sheet like any picture.
    "socialMedia": false,
    "unrestrictedWebAccess": false,
    "lootBox": true,
    "advertising": true,
    "healthOrWellnessTopics": false,
    // No age gate and no in-app parental controls: there is nothing in the game to gate.
    "parentalControls": false,
    "ageAssurance": false,
]
// Sent only when an answer differs from what App Store Connect holds, so pushing the listing
// for a new language never touches the rating.
let answered = ASC.attributes(ASC.one(ASC.call("GET", "/v1/appInfos/\(infoID)/ageRatingDeclaration")))
func said(_ value: Any?) -> String {
    switch value {
    case let flag as Bool: flag ? "1" : "0"
    case let number as NSNumber: number.stringValue
    case let text as String: text
    default: "nil"
    }
}
let changed = declaration.keys.sorted().filter { said(declaration[$0]) != said(answered[$0]) }
if changed.isEmpty {
    print("  age rating: answers unchanged")
} else {
    ASC.call("PATCH", "/v1/ageRatingDeclarations/\(infoID)", [
        "data": ["type": "ageRatingDeclarations", "id": infoID, "attributes": declaration],
    ])
    print("  age rating: answered again (\(changed.joined(separator: ", ")))")
}
let rated = ASC.attributes(ASC.one(ASC.call("GET", "/v1/appInfos/\(infoID)")))
print("  age rating: \(rated["appStoreAgeRating"] as? String ?? "not computed yet")")

// MARK: The version

// A live app takes a new listing only on a new version: SCOPA_VERSION=1.0.1 opens one when
// none is being prepared. Apple copies the live version's text and screenshots into it.
let isEditable: ([String: Any]) -> Bool = {
    let attributes = ASC.attributes($0)
    return attributes["platform"] as? String == "IOS"
        && ASC.editableVersionStates.contains(attributes["appVersionState"] as? String ?? "")
}
var prepared = ASC.many(ASC.call("GET", "/v1/apps/\(app.id)/appStoreVersions")).first(where: isEditable)
if prepared == nil, let wanted = ASC.environment["SCOPA_VERSION"] {
    ASC.call("POST", "/v1/appStoreVersions", [
        "data": ["type": "appStoreVersions",
                 "attributes": ["platform": "IOS", "versionString": wanted],
                 "relationships": ["app": ASC.link("apps", app.id)]],
    ])
    print("  version \(wanted): opened")
    prepared = ASC.many(ASC.call("GET", "/v1/apps/\(app.id)/appStoreVersions")).first(where: isEditable)
}
guard let version = prepared else { ASC.fail("no iOS version being prepared (SCOPA_VERSION=x.y.z opens one)") }
let versionID = ASC.id(version)
let versionString = ASC.attributes(version)["versionString"] as? String ?? "?"

ASC.call("PATCH", "/v1/appStoreVersions/\(versionID)", [
    "data": ["type": "appStoreVersions", "id": versionID,
             "attributes": ["copyright": "2026 Quentin Vedrenne", "releaseType": "AFTER_APPROVAL"]],
])
print("  version \(versionString): copyright set")

let versionLocalizations = ASC.many(ASC.call("GET", "/v1/appStoreVersions/\(versionID)/appStoreVersionLocalizations"))
for listing in listings {
    // `whatsNew` is left alone: it describes a build rather than the game, so it is keyed
    // by version in Tools/ReleaseNotes and pushed by Tools/push-release-notes.sh. Apple
    // rejects it on a first release.
    let fields: [String: Any] = ["description": listing.description, "keywords": listing.keywords,
                                 "promotionalText": listing.promotional, "supportUrl": supportURL,
                                 "marketingUrl": marketingURL]
    if let known = versionLocalizations.first(where: { ASC.attributes($0)["locale"] as? String == listing.locale }) {
        ASC.call("PATCH", "/v1/appStoreVersionLocalizations/\(ASC.id(known))", [
            "data": ["type": "appStoreVersionLocalizations", "id": ASC.id(known), "attributes": fields],
        ])
        print("  \(listing.locale): description and keywords updated")
    } else {
        var create = fields
        create["locale"] = listing.locale
        ASC.call("POST", "/v1/appStoreVersionLocalizations", [
            "data": ["type": "appStoreVersionLocalizations", "attributes": create,
                     "relationships": ["appStoreVersion": ASC.link("appStoreVersions", versionID)]],
        ])
        print("  \(listing.locale): description added")
    }
}

// MARK: What review needs to know

// Written for a reviewer who has never seen the game and has one device.
let notes = """
No account, sign-up or demo credentials are needed. Everything opens from the lobby.

Fastest way to see a full game on one device: on the lobby, open Friends & bots and tap \
Quick game (a game against a bot), open Campaign (solo stages against bots), or, in \
Friends & bots, Pass the phone, which runs a whole table on a single device. The rules \
are in Settings ("How to play"), and an optional coach explains every card in hand.

Game Center: signing in is optional. It is used for ranked and casual games against \
strangers (the Online door on the lobby), for inviting a Game Center friend, and to keep \
progress the same on a player's iPhone and iPad. Quick game, Pass the phone, Nearby and a \
table code all work signed out. Online never leaves a reviewer waiting: a few seconds \
into a search, the player is offered a game against the house (a bot), and can take it \
at once.

Playing another person needs a second device. Nearby uses Wi-Fi and Bluetooth directly \
between devices. A table code (in Friends & bots: "Open a table" or "Join a friend's \
table", then "With a code") connects two devices through our own relay server without any \
sign-in; the relay passes moves in real time and keeps nothing once the table closes.

Currency: denari are earned by playing, by the daily deal, by the campaign, by one \
free spin a day of the daily wheel (its odds are listed in the wheel's sheet), and by \
choosing to watch a rewarded ad. Denari buy cosmetics only — felts, card backs, table \
marks, reaction sets — and card packs for a collectible album. Pack contents are random, \
the odds are shown before opening ("What is in a pack"), a pack never repeats a card \
already owned, and a free pack also comes every three games. Nothing bought or won \
changes how a hand is played or scored.

In-app purchases: one is on sale, "Scopa without ads" (the "No ads" button on the lobby, \
or Settings). It is a non-consumable: it removes the banner and the ad between games for \
good, and comes with a gift of denari, a card pack, and half as many denari again on \
every finished game. "Restore purchases" is on its sheet and in Settings. The build can \
also show three consumable bags of denari ("Buy a bag of denari" in the Shop): they are \
set up in App Store Connect but are not submitted with this version, so the App Store \
does not sell them.

No wagering: denari cannot be staked on the result of a game, and nothing can be cashed \
out or traded.

Ads: Google AdMob — a banner in the lobby, an occasional interstitial at the end of a \
game, and the optional rewarded ad above. "Scopa without ads" takes the banner and the \
interstitials away. In the EEA, Google's consent form appears \
on first launch and can be reopened from Settings > Your privacy choices. The App Tracking \
Transparency prompt is shown before any ad request; declining it leaves the game identical.

Privacy policy: \(privacyURL)
"""

let existingDetail = ASC.one(ASC.call("GET", "/v1/appStoreVersions/\(versionID)/appStoreReviewDetail"))
var contact: [String: Any] = [
    "contactFirstName": "Quentin",
    "contactLastName": "Vedrenne",
    "contactEmail": "contact@quentinvedrenne.com",
    "demoAccountRequired": false,
    "notes": notes,
]
if let phone = ASC.environment["SCOPA_CONTACT_PHONE"] { contact["contactPhone"] = phone }

if ASC.id(existingDetail).isEmpty {
    ASC.call("POST", "/v1/appStoreReviewDetails", [
        "data": ["type": "appStoreReviewDetails", "attributes": contact,
                 "relationships": ["appStoreVersion": ASC.link("appStoreVersions", versionID)]],
    ])
    print("  review notes: added")
} else {
    ASC.call("PATCH", "/v1/appStoreReviewDetails/\(ASC.id(existingDetail))", [
        "data": ["type": "appStoreReviewDetails", "id": ASC.id(existingDetail), "attributes": contact],
    ])
    print("  review notes: updated")
}

print("done — \(listings.count) languages")
