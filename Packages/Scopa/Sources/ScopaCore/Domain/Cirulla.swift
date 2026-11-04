/// What a seat declares at Cirulla for the scope it is worth: its hand as it is dealt, or,
/// the dealer, the four cards laid face up. The table declares for everybody, at the deal.
public enum Declaration: String, CaseIterable, Codable, Sendable, Hashable {
    /// A hand worth nine or less, the picture cards counting 8, 9 and 10: three scope.
    case buona
    /// Three of a kind in hand: ten scope. Where a hand is both, only this counts.
    case decino
    /// The four cards dealt face up add up to fifteen: the dealer takes them, a scopa.
    case quindici
    /// Or to thirty: the dealer takes them, two scope.
    case trenta

    /// What it adds to the side's scope.
    public var scope: Int {
        switch self {
        case .buona: 3
        case .decino: 10
        case .quindici: 1
        case .trenta: 2
        }
    }
}

/// Cirulla, as Genoa plays it, on top of the classic game: what a card may take, and what
/// is declared at the deal. Scored like the classic game, plus the napola as the piccola
/// and every declaration as scope.
public enum Cirulla {
    /// Every legal take for `card`. A card of its own rank on the table must be taken, as
    /// ever; otherwise it may take a sum equal to it, or cards that make fifteen with it.
    /// An ace sweeps a table with no ace on it, and on one with an ace may take that ace or
    /// make fifteen.
    static func captureOptions(for card: Card, on table: [Card]) -> [[Card]] {
        guard !table.isEmpty else { return [] }
        let fifteens = Rules.subsets(of: table, summingTo: 15 - card.rank.rawValue)
        let singles = table.filter { $0.rank == card.rank }
        if card.rank == .ace { return singles.isEmpty ? [table] : singles.map { [$0] } + fifteens }
        if !singles.isEmpty { return singles.map { [$0] } }
        let smaller = table.filter { $0.rank < card.rank }
        return Rules.subsets(of: smaller, summingTo: card.rank.rawValue) + fifteens
    }

    /// Whether a take is a fifteen rather than a match or a sum: the card played and what
    /// it took add up to fifteen. A match or a sum never does, a card being worth half of
    /// fifteen at most.
    public static func isFifteen(playing card: Card, taking captures: [Card]) -> Bool {
        guard !captures.isEmpty, card.rank.rawValue + captures.rankSum == 15 else { return false }
        // An ace that met no ace swept the table, whatever it all came to.
        return card.rank != .ace || captures.contains { $0.rank == .ace }
    }

    /// What a hand of three declares, if anything. The matta counts as whatever helps.
    public static func declaration(for hand: [Card]) -> Declaration? {
        guard hand.count == 3 else { return nil }
        let others = hand.filter { $0 != .matta }
        let ranks = Set(others.map(\.rank))
        if ranks.count == 1 { return .decino }
        // The matta is at least an ace, so it adds one to the sum.
        let least = others.rankSum + (hand.count - others.count)
        return least <= 9 ? .buona : nil
    }

    /// What the four cards laid face up declare for the dealer, if anything. The matta
    /// counts as whichever card from ace to king makes thirty, or else fifteen.
    public static func declaration(forTable table: [Card]) -> Declaration? {
        guard table.count == 4 else { return nil }
        let others = table.filter { $0 != .matta }
        let sum = others.rankSum
        guard others.count < table.count else { return sum == 15 ? .quindici : (sum == 30 ? .trenta : nil) }
        let card = 1...Rank.king.rawValue
        if card.contains(30 - sum) { return .trenta }
        return card.contains(15 - sum) ? .quindici : nil
    }

    // MARK: At the deal

    /// What is declared as a deal lands, at a Cirulla table: the dealer's table, when
    /// `dealer` opens a round, then the hands in the order they play. Nothing elsewhere.
    static func declarations(in round: inout Round, dealer: Int?, _ config: GameConfiguration) -> [GameEvent] {
        guard config.house.contains(.cirulla) else { return [] }
        let table = dealer.map { dealerTakes(&round, dealer: $0, config) } ?? []
        return table + declareHands(&round, config)
    }

    /// The dealer's take of a table that makes fifteen or thirty, at the start of a round.
    private static func dealerTakes(_ round: inout Round, dealer: Int, _ config: GameConfiguration) -> [GameEvent] {
        guard let call = declaration(forTable: round.table) else { return [] }
        let side = config.side(ofSeat: dealer)
        let cards = round.table
        round.captures[side] += cards
        round.table.removeAll()
        round.lastCaptureSide = side
        round.scope[side] += call.scope
        return [.declared(seat: dealer, call: call, cards: cards)]
    }

    /// Every hand just dealt that declares, in the order the seats play.
    private static func declareHands(_ round: inout Round, _ config: GameConfiguration) -> [GameEvent] {
        var events: [GameEvent] = []
        var seat = round.turnSeat
        for _ in 0..<config.seatCount {
            if let call = declaration(for: round.hands[seat]) {
                round.scope[config.side(ofSeat: seat)] += call.scope
                events.append(.declared(seat: seat, call: call, cards: round.hands[seat]))
            }
            seat = config.nextSeat(after: seat)
        }
        return events
    }

    /// The deck is shuffled again while two aces or more would land face up: an ace
    /// could not then sweep anything until they were gone.
    static func misdeals(_ table: ArraySlice<Card>) -> Bool {
        table.count { $0.rank == .ace } >= 2
    }
}
