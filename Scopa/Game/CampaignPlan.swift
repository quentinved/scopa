import Foundation
import ScopaCore
import ScopaRewards

/// The road itself, region by region, read from `Content/campaign.json`: the one copy the
/// iPhone, Android and the server all read, so a table is written down once. See
/// `Content/README.md` for adding one. Ids are written down against the stars, so a stage
/// keeps its id for good once shipped; places and names may change freely.
///
/// Difficulty climbs one pip about every six tables: Liguria teaches, Piemonte holds the
/// easy bot a little longer while the twists arrive, Napoli and Sicilia ask for the normal
/// bot's full attention, Venezia brings in the search, Roma never lets it go. The twists
/// are tables the engine already deals: three or four chairs, a partner, a clock, the
/// classic primiera, a longer game. Piemonte, put in after the rest had shipped, keeps the
/// classic rules; each region after it teaches one house rule of its own: the napola in
/// Napoli, asso piglia tutto in Sicilia, re bello in Venezia, and the scopone in Roma.
///
/// The games are short: six points for most tables, seven for a longer one, eight at most
/// for the last tables of the road. Eleven made a sitting of a single table. A game already
/// dealt keeps the target it was dealt with.
///
/// The second road, after Roma, has no stronger bot to climb to: it stays at the normal and
/// the hard ones and changes the game instead. Toscana starts you behind, Puglia plays a
/// single round, Sardegna deals every hand face up, and Lombardia sits you down three times
/// in a row. Each mode stays on the road once taught, mixed with the twists of the first.
/// A comeback is two points at every target: measured between level players, it leaves
/// the one behind about one game in three.
///
/// The third road, after Lombardia, brings in nothing new. It mixes every rule and mode taught,
/// keeps a breather or two at the easy bot, and ends each region at a boss of its own, a local
/// who is not Hugo: one twist on the hard bot, or a torneo whose last games are, and never two
/// heavy twists at once, so the boss is the region's hardest table and still one to win. A
/// table may carry a `line`, a joke about the place on its card.
///
/// La Superba, last, goes back to Genova and teaches Cirulla, the city's own game, the way the
/// first road's regions each taught a rule: heads-up or in teams, as it is played, and to 31,
/// a round of it being worth about four classic ones. The last table is Genova's own 51. A
/// comeback there is six points, measured as the classic two were: between level bots, the one
/// behind still wins about one game in three.
///
/// The fourth road is for whoever got home: Genova's quay, the liner and New York. Its two
/// regions at sea deal tables the road never has, Hugo across the table with somebody else
/// beside you, il baro who sees your hand, a torneo of five, each lit at an hour of its own;
/// La Merica, on land, goes back to the third road's way of mixing what is taught.
///
/// Le Feste is a coda of one region: the holidays at home, where the people met on the road
/// are the family. It teaches nothing new and mixes what the fourth road did, down to a boss
/// who sees your hand.
extension CampaignRegion {
    typealias Plan = CampaignStage.Plan
    typealias Rival = CampaignStage.Rival

    static let plan: [[Plan]] = CampaignContent.bundled.regions.map(\.stages)

    /// This region's entry in the file: its name, tagline, rule or mode, gate and prize.
    var content: CampaignContent.Region { CampaignContent.bundled.regions[index] }
}

/// `campaign.json`, decoded once. Checked on the way in: an entry for every region the code
/// draws, in its order, six tables each. A file that breaks that never leaves the simulator.
struct CampaignContent: Decodable {
    struct Region: Decodable {
        let id: String
        /// The same word in every language.
        let title: String
        /// A String Catalog key.
        let tagline: String
        let rule: HouseRule?
        let mode: CampaignMode?
        /// See `CampaignRegion.starsToOpen`.
        let starsToOpen: Int?
        let pack: PackTier
        let prize: CampaignRegion.Prize
        let stages: [CampaignStage.Plan]

        private enum Keys: String, CodingKey { case id, title, tagline, rule, mode, starsToOpen, pack, prize, stages }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: Keys.self)
            id = try values.decode(String.self, forKey: .id)
            title = try values.decode(String.self, forKey: .title)
            tagline = try values.decode(String.self, forKey: .tagline)
            rule = try values.decodeIfPresent(HouseRule.self, forKey: .rule)
            mode = try values.decodeIfPresent(String.self, forKey: .mode).map { try CampaignContent.named($0) }
            starsToOpen = try values.decodeIfPresent(Int.self, forKey: .starsToOpen)
            pack = try values.decode(PackTier.self, forKey: .pack)
            prize = try CampaignRegion.Prize(values.decode([String: String].self, forKey: .prize))
            stages = try values.decode([CampaignStage.Plan].self, forKey: .stages)
        }
    }

    let regions: [Region]

    static let bundled = ContentFile.load("campaign", decode)

    static func decode(_ data: Data) throws -> CampaignContent {
        let content = try JSONDecoder().decode(CampaignContent.self, from: data)
        let ids = content.regions.map(\.id)
        guard ids == CampaignRegion.allCases.map(\.rawValue) else { throw Problem("regions \(ids), not the code's") }
        if let short = content.regions.first(where: { $0.stages.count != CampaignRegion.perRegion }) {
            throw Problem("\(short.id) has \(short.stages.count) tables, not \(CampaignRegion.perRegion)")
        }
        return content
    }

    struct Problem: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// A raw value the file names, or what is wrong with it.
    static func named<T: RawRepresentable>(_ raw: String) throws -> T where T.RawValue == String {
        guard let value = T(rawValue: raw) else { throw Problem("no \(T.self) named \(raw)") }
        return value
    }
}

extension CampaignRegion.Prize {
    /// `{"mark": "sail"}`, `{"cornice": "onde"}`, `{"tapis": "damasco"}`, `{"felt": "vigna"}` or
    /// `{"skin": "piacentina"}`, by raw value.
    init(_ entry: [String: String]) throws {
        guard entry.count == 1, let (kind, raw) = entry.first.map({ ($0.key, $0.value) }) else {
            throw CampaignContent.Problem("prize \(entry)")
        }
        switch kind {
        case "mark": self = try .mark(CampaignContent.named(raw))
        case "cornice": self = try .cornice(CampaignContent.named(raw))
        case "tapis": self = try .tapis(CampaignContent.named(raw))
        case "felt": self = try .felt(CampaignContent.named(raw))
        case "skin": self = try .skin(CampaignContent.named(raw))
        default: throw CampaignContent.Problem("no prize kind \(kind)")
        }
    }
}

/// A table as the file writes it: what the Swift leaves to its defaults may be left out.
extension CampaignStage.Plan: Decodable {
    private enum Keys: String, CodingKey {
        case id, place, opponent, difficulty, target, seating, clock, primiera, house, deficit, openHands, rivals, line
        case partner, baro, hour
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        self.init(id: try values.decode(String.self, forKey: .id),
                  place: try values.decode(String.self, forKey: .place),
                  opponent: try values.decode(String.self, forKey: .opponent),
                  difficulty: try values.decode(Int.self, forKey: .difficulty),
                  target: try values.decode(Int.self, forKey: .target))
        if let seating = try values.decodeIfPresent(String.self, forKey: .seating) {
            self.seating = try CampaignStage.Seating(named: seating)
        }
        clock = try values.decodeIfPresent(TurnClock.self, forKey: .clock) ?? clock
        primiera = try values.decodeIfPresent(PrimieraRule.self, forKey: .primiera) ?? primiera
        house = Set(try values.decodeIfPresent([HouseRule].self, forKey: .house) ?? [])
        deficit = try values.decodeIfPresent(Int.self, forKey: .deficit) ?? deficit
        openHands = try values.decodeIfPresent(Bool.self, forKey: .openHands) ?? openHands
        rivals = try values.decodeIfPresent([CampaignStage.Rival].self, forKey: .rivals) ?? rivals
        line = try values.decodeIfPresent(String.self, forKey: .line)
        partner = try values.decodeIfPresent(String.self, forKey: .partner)
        baro = try values.decodeIfPresent(Bool.self, forKey: .baro) ?? baro
        hour = try values.decodeIfPresent(String.self, forKey: .hour).map { try CampaignContent.named($0) }
    }
}

extension CampaignStage.Rival: Decodable {
    private enum Keys: String, CodingKey { case opponent, difficulty }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        self.init(opponent: try values.decode(String.self, forKey: .opponent),
                  difficulty: try values.decode(Int.self, forKey: .difficulty))
    }
}

extension CampaignStage.Seating {
    init(named name: String) throws {
        switch name {
        case "duel": self = .duel
        case "three": self = .three
        case "four": self = .four
        case "teams": self = .teams
        default: throw CampaignContent.Problem("no seating \(name)")
        }
    }
}
