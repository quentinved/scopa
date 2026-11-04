import Foundation
@testable import ScopaCore

/// A JSON document put together by hand, so whatever `JSONEncoder` wrote can be dropped in
/// byte for byte and big integers and bit patterns never pass through a `Double`.
indirect enum J {
    case raw(String)
    case obj([(String, J)])
    case arr([J])
    case str(String)
    case int(Int)
    case u64(UInt64)
    case bool(Bool)
    case null

    func render(_ out: inout String) {
        switch self {
        case .raw(let text): out += text
        case .obj(let pairs):
            out += "{"
            for (index, (key, value)) in pairs.enumerated() {
                if index > 0 { out += "," }
                out += quote(key)
                out += ":"
                value.render(&out)
            }
            out += "}"
        case .arr(let items):
            out += "["
            for (index, value) in items.enumerated() {
                if index > 0 { out += "," }
                value.render(&out)
            }
            out += "]"
        case .str(let text): out += quote(text)
        case .int(let number): out += String(number)
        case .u64(let number): out += String(number)
        case .bool(let flag): out += flag ? "true" : "false"
        case .null: out += "null"
        }
    }
}

func quote(_ text: String) -> String {
    var out = "\""
    for scalar in text.unicodeScalars {
        switch scalar {
        case "\"": out += "\\\""
        case "\\": out += "\\\\"
        case "\n": out += "\\n"
        case "\t": out += "\\t"
        case "\r": out += "\\r"
        default:
            if scalar.value < 0x20 {
                out += String(format: "\\u%04x", scalar.value)
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
    }
    return out + "\""
}

let encoder = JSONEncoder()

/// Exactly what the app writes.
func enc<T: Encodable>(_ value: T) -> J {
    .raw(String(decoding: try! encoder.encode(value), as: UTF8.self))
}

/// A double as its bits, so the comparison on the other side is exact.
func dbl(_ value: Double) -> J { .u64(value.bitPattern) }

func opt<T>(_ value: T?, _ make: (T) -> J) -> J { value.map(make) ?? .null }

nonisolated(unsafe) var outDir = URL(fileURLWithPath: "../scopa-rules/tests/golden")

func write(_ name: String, _ value: J) {
    var text = ""
    value.render(&text)
    text += "\n"
    try! text.write(to: outDir.appendingPathComponent("\(name).json"), atomically: true, encoding: .utf8)
    print("wrote \(name).json (\(text.utf8.count) bytes)")
}

// MARK: Tables

func players(_ count: Int) -> [Player] {
    (0..<count).map { Player(id: PlayerID(rawValue: "p\($0)"), name: "P\($0)") }
}

func config(_ seats: Int, teams: Bool = false, target: Int = 11, clock: TurnClock = .off,
            primiera: PrimieraRule = .default, ties: TieRule = .default, house: Set<HouseRule> = [],
            headStart: [Int] = [], openHands: Bool = false, players custom: [Player]? = nil) -> GameConfiguration {
    try! GameConfiguration(players: custom ?? players(seats), teams: teams, targetScore: target, turnClock: clock,
                           primiera: primiera, ties: ties, house: house, headStart: headStart, openHands: openHands)
}

func strengthJ(_ strength: BotStrength) -> J {
    .obj([("searches", .bool(strength.searches)), ("follows", dbl(strength.follows))])
}

func digestJ(_ digest: EventDigest) -> J {
    .obj([
        ("playedSeat", opt(digest.playedSeat) { .int($0) }),
        ("playedCard", opt(digest.playedCard) { enc($0) }),
        ("captured", enc(digest.captured)),
        ("sweptSeat", opt(digest.sweptSeat) { .int($0) }),
        ("declarations", .arr(digest.declarations.map {
            .obj([("seat", .int($0.seat)), ("call", .str($0.call.rawValue)), ("cards", enc($0.cards))])
        })),
        ("leftovers", opt(digest.leftovers) { .obj([("side", .int($0.side)), ("cards", enc($0.cards))]) }),
        ("touchesLeftovers", .bool(digest.touchesLeftovers)),
        ("roundScore", opt(digest.roundScore) { enc($0) }),
        ("winnerSide", opt(digest.winnerSide) { .int($0) }),
        ("sweeps", .bool(digest.sweeps)),
        ("isRefill", .bool(digest.isRefill)),
        ("startsARound", .bool(digest.startsARound)),
    ])
}

func noteJ(_ note: Coach.Note) -> J {
    func plain(_ name: String) -> J { .obj([("note", .str(name))]) }
    func valued(_ name: String, _ value: Int) -> J { .obj([("note", .str(name)), ("value", .int(value))]) }
    switch note {
    case .sweeps: return plain("sweeps")
    case .makesFifteen: return plain("makesFifteen")
    case .takesSettebello: return plain("takesSettebello")
    case .takesCoins(let count): return valued("takesCoins", count)
    case .takesCards(let count): return valued("takesCards", count)
    case .takesTheLeftovers: return plain("takesTheLeftovers")
    case .onlyMove: return plain("onlyMove")
    case .nothingMatches: return plain("nothingMatches")
    case .cheapestToLose: return plain("cheapestToLose")
    case .givesTheSettebello: return plain("givesTheSettebello")
    case .givesACoin: return plain("givesACoin")
    case .givesAGoodCard(let rank): return valued("givesAGoodCard", rank.rawValue)
    case .leavesASweep(let rank): return valued("leavesASweep", rank.rawValue)
    case .leavesTheSettebello: return plain("leavesTheSettebello")
    }
}

func counselJ(_ counsel: Coach.Counsel) -> J {
    .obj([
        ("card", enc(counsel.card)), ("captures", enc(counsel.captures)), ("sweeps", .bool(counsel.sweeps)),
        ("standing", .str(counsel.standing.rawValue)),
        ("reasons", .arr(counsel.reasons.map(noteJ))), ("warnings", .arr(counsel.warnings.map(noteJ))),
    ])
}

func readingJ(_ reading: Coach.Reading) -> J {
    .obj([
        ("card", enc(reading.card)), ("captures", enc(reading.captures)), ("sweeps", .bool(reading.sweeps)),
        ("notes", .arr(reading.notes.map(noteJ))), ("answer", opt(reading.answer, counselJ)),
    ])
}

func moveReviewJ(_ review: MoveReview) -> J {
    .obj([
        ("id", .int(review.id)), ("round", .int(review.round)), ("seat", .int(review.seat)),
        ("move", enc(review.move)), ("best", enc(review.best)), ("gap", .int(review.gap)),
        ("verdict", .str(review.verdict.rawValue)), ("sweeps", .bool(review.sweeps)),
    ])
}

func summaryJ(_ summary: GameReview.Summary) -> J {
    .obj([
        ("accuracy", .int(summary.accuracy)),
        ("counts", .arr(Verdict.allCases.compactMap { verdict in
            summary.counts[verdict].map { .arr([.str(verdict.rawValue), .int($0)]) }
        })),
        ("lessons", .arr(summary.lessons.map { .int($0.id) })),
        ("highlights", .arr(summary.highlights.map { .int($0.id) })),
        ("praiseCount", .int(summary.praiseCount)),
        ("lessonCount", .int(summary.lessonCount)),
    ])
}

func tapJ(_ tap: HandSelection.HandTap) -> J { .str(tap == .play ? "play" : "select") }

func actionJ(_ action: HandSelection.Action?) -> J {
    guard let action else { return .null }
    switch action {
    case .lay: return .obj([("action", .str("lay"))])
    case .take(let cards, let sweeps):
        return .obj([("action", .str("take")), ("cards", enc(cards)), ("sweeps", .bool(sweeps))])
    case .chooseWhatToTake: return .obj([("action", .str("chooseWhatToTake"))])
    case .notAllowed: return .obj([("action", .str("notAllowed"))])
    }
}

/// A set of cards in deck order, so both sides list it the same way.
func ordered(_ cards: Set<Card>) -> [Card] { Deck.standard.filter(cards.contains) }

func selectionJ(_ selection: HandSelection, _ view: PlayerView) -> J {
    .obj([
        ("card", opt(selection.card) { enc($0) }),
        ("chosen", enc(ordered(selection.chosen))),
        ("action", actionJ(selection.action(in: view))),
        ("move", opt(selection.move(in: view)) { enc($0) }),
    ])
}
