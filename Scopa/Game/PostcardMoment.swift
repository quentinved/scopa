import Foundation
import ScopaCore

/// A game worth a postcard, and why. Most games are not.
///
/// The four the cards make were set against twenty thousand games between two normal bots:
/// each comes in one game in forty to sixty, and together about one in fifteen; against
/// the easy bot, one in ten. The other two come once a region and once a league.
enum PostcardMoment: Equatable {
    /// Four sweeps or more by your side in one round. One game in forty.
    case raffica(sweeps: Int)
    /// Every other side held to a sixth of the target: eleven to one. One game in sixty.
    case senzaStoria
    /// Won from five points or more behind at the end of a round. One game in forty.
    case rimonta(behind: Int)
    /// A napola running to the six of coins or past it. One napola table in sixteen.
    case granNapola(length: Int)
    /// A campaign region's last table, won for the first time.
    case saluti(CampaignRegion)
    /// Up into a new league on the ranked ladder.
    case promozione(League)

    static let rafficaSweeps = 4
    static let rimontaBehind = 5
    static let granNapolaLength = 6

    /// The name on the card, the same words in every language, like a house rule's.
    var title: String {
        switch self {
        case .raffica: "Raffica"
        case .senzaStoria: "Senza storia"
        case .rimonta: "Rimonta"
        case .granNapola: "Gran napola"
        case .saluti(let region): region.title
        case .promozione: "Promozione"
        }
    }

    /// The line over the title, in the hand a real card has it in.
    var greeting: String {
        if case .saluti(let region) = self { return region.saluti }
        return "Saluti dal tavolo"
    }

    /// What the title means, in the reader's language.
    func gloss(locale: Locale) -> String {
        switch self {
        case .raffica(let sweeps): String(localized: "\(sweeps) sweeps in one round", locale: locale)
        case .senzaStoria: String(localized: "No contest from first card to last", locale: locale)
        case .rimonta(let behind): String(localized: "Won from \(behind) points behind", locale: locale)
        case .granNapola(let length): String(localized: "\(length) coins in a run, from the ace", locale: locale)
        case .saluti(let region): String(localized: "\(region.title): the last table, won", locale: locale)
        case .promozione(let league):
            String(localized: "Up to \(league.title(locale: locale)) on the ranked ladder", locale: locale)
        }
    }
}

extension CampaignRegion {
    /// "Saluti dalla Liguria": the preposition is the region's own. A city takes a bare
    /// "da"; a region takes the article its name does, read off how the name is spelt.
    var saluti: String {
        switch self {
        case .napoli, .venezia, .roma, .superba, .traversata, .tempesta, .merica, .feste: return "Saluti da"
        default:
            if title == "Marche" { return "Saluti dalle" }
            if "AEIOU".contains(title.prefix(1)) { return "Saluti dall'" }
            return title.hasSuffix("a") ? "Saluti dalla" : "Saluti dal"
        }
    }
}

extension PostcardMoment {
    /// The moment a finished game makes, the rarest first, or nil for an ordinary game.
    /// Only a game won: a postcard is sent from a good table.
    static func of(_ story: GameStory, won: Bool, region: CampaignRegion?, league: League?) -> PostcardMoment? {
        guard won else { return nil }
        if let region { return .saluti(region) }
        if let league { return .promozione(league) }
        if let behind = story.behind, behind >= rimontaBehind { return .rimonta(behind: behind) }
        if story.isLopsided { return .senzaStoria }
        if let most = story.sweeps.map(\.count).max(), most >= rafficaSweeps { return .raffica(sweeps: most) }
        if story.napola >= granNapolaLength { return .granNapola(length: story.napola) }
        return nil
    }

    /// The cards the postcard fans out: what made the moment, or else the last take.
    func cards(from story: GameStory) -> [Card] {
        let cards: [Card] = switch self {
        case .raffica: story.sweeps.max { $0.count < $1.count } ?? []
        case .senzaStoria: story.primiera
        case .granNapola(let length): Rank.allCases.prefix(length).map { Card($0, of: .coins) }
        case .rimonta, .saluti, .promozione: story.lastTake
        }
        return Array((cards.isEmpty ? Self.house : cards).prefix(7))
    }

    /// The masthead's three, for a game with nothing better to show.
    private static let house = [Card(.ace, of: .clubs), Card.settebello, Card(.knight, of: .cups)]
}
