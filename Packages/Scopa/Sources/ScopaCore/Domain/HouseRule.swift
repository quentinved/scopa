/// A regional rule a table may play on top of classic Scopa. Any mix may be on at once;
/// none of them is the rulebook game.
public enum HouseRule: String, CaseIterable, Codable, Sendable, Hashable {
    /// Four in two teams, ten cards each and nothing on the table: the whole deck is dealt at once.
    case scopone
    /// The king of coins is a point of its own, like the settebello.
    case reBello
    /// Ace, two and three of coins score three, and one more for every coin that runs on from them.
    case napola
    /// An ace takes everything on the table. Taking it all that way is not a scopa.
    case assoPigliaTutto
    /// Genoa's game: a card also takes whatever makes fifteen with it, an ace sweeps a table
    /// with no ace on it, and a weak hand or three of a kind is declared for scope. The
    /// napola is counted too, as the piccola. See `Cirulla`.
    case cirulla

    /// The rules every build has played since house rules came in. A player whose build
    /// never said what it plays is taken to play these and nothing newer.
    public static let original: Set<HouseRule> = [.scopone, .reBello, .napola, .assoPigliaTutto]

    /// Rules that cannot share a table with this one, so picking it takes them off. Cirulla
    /// deals three and has its own ace; the napola it already counts, as the piccola.
    public var clashes: Set<HouseRule> {
        switch self {
        case .cirulla: [.scopone, .assoPigliaTutto, .napola]
        case .scopone, .assoPigliaTutto: [.cirulla]
        case .reBello, .napola: []
        }
    }

    /// Rules this one plays already, under another name.
    public var includes: Set<HouseRule> { self == .cirulla ? [.napola] : [] }

    /// The score a table playing this rule is played to, where it is not the classic 11:
    /// Genoa plays Cirulla to 51, a round of it being worth about four classic ones.
    public var playedTo: Int? { self == .cirulla ? 51 : nil }
}

public extension Set where Element == HouseRule {
    /// Whether playing `card` and clearing the table that way scores a scopa. An ace that
    /// takes everything because it may is not a sweep anyone earned, except at Cirulla,
    /// whose ace only sweeps a table with no ace on it, and whose ace governs where both are on.
    func sweepScores(playing card: Card) -> Bool {
        card.rank != .ace || contains(.cirulla) || !contains(.assoPigliaTutto)
    }

    /// Whether the napola is counted: on its own, or as Cirulla's piccola. Once either way.
    var scoresNapola: Bool { contains(.napola) || contains(.cirulla) }

    /// The table's rules with `rule` turned on, and whatever clashes with it turned off.
    func picking(_ rule: HouseRule) -> Set<HouseRule> {
        subtracting(rule.clashes).union([rule])
    }
}
