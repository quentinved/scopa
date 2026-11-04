import Foundation
@testable import ScopaCore

/// The standard library's randomness, as the rules lean on it.
func randomFixture() -> J {
    var seeds: [J] = []
    for seed: UInt64 in [0, 1, 2, 42, 0x9E37_79B9_7F4A_7C15, .max] {
        var rng = SeededGenerator(seed: seed)
        seeds.append(.obj([("seed", .u64(seed)), ("next", .arr((0..<8).map { _ in .u64(rng.next()) }))]))
    }

    // Large bounds land in the rejection loop about half the time.
    var bounded: [J] = []
    var rng = SeededGenerator(seed: 7)
    let bounds: [UInt64] = [1, 2, 3, 5, 7, 10, 40, 100, (1 << 32) + 1, (1 << 63) + 1, (1 << 63) + 12_345,
                            3 << 62, .max - 1, .max]
    for _ in 0..<6 {
        for bound in bounds { bounded.append(.arr([.u64(bound), .u64(rng.next(upperBound: bound))])) }
    }

    var ints: [J] = []
    rng = SeededGenerator(seed: 9)
    let ranges: [(Int, Int)] = [(0, 1), (0, 2), (0, 40), (-5, 5), (-100, -3), (Int.min, Int.max), (0, Int.max), (Int.min, 0)]
    for (low, high) in ranges {
        for _ in 0..<6 { ints.append(.arr([.int(low), .int(high), .int(Int.random(in: low..<high, using: &rng))])) }
    }

    rng = SeededGenerator(seed: 11)
    let doubles = (0..<64).map { _ in dbl(Double.random(in: 0..<1, using: &rng)) }

    var shuffles: [J] = []
    for seed: UInt64 in 0..<12 {
        for count in [0, 1, 2, 3, 5, 10, 40] {
            var rng = SeededGenerator(seed: seed)
            let shuffled = Array(0..<count).shuffled(using: &rng)
            shuffles.append(.obj([("seed", .u64(seed)), ("count", .int(count)),
                                  ("shuffled", .arr(shuffled.map { .int($0) })), ("after", .u64(rng.next()))]))
        }
    }

    var elements: [J] = []
    rng = SeededGenerator(seed: 13)
    for count in 1...16 { elements.append(.arr([.int(count), .int(Array(0..<count).randomElement(using: &rng)!)])) }
    let elementsAfter = rng.next()

    return .obj([
        ("seeds", .arr(seeds)), ("bounded", .arr(bounded)), ("ints", .arr(ints)), ("doubles", .arr(doubles)),
        ("shuffles", .arr(shuffles)), ("elements", .arr(elements)), ("elementsAfter", .u64(elementsAfter)),
    ])
}

/// Shuffled decks, with and without the tables that reshuffle.
func deckFixture() -> J {
    let tables: [(String, GameConfiguration?)] = [
        ("none", nil),
        ("classic2", config(2)),
        ("three", config(3)),
        ("fourTeams", config(4, teams: true)),
        ("scopone", config(4, teams: true, house: [.scopone])),
        ("asso", config(2, house: [.assoPigliaTutto])),
        ("assoScopone", config(4, teams: true, house: [.scopone, .assoPigliaTutto])),
        ("napolaReBello", config(3, house: [.napola, .reBello])),
        ("cirulla", config(2, house: [.cirulla])),
        ("cirullaAsso", config(4, teams: true, house: [.cirulla, .assoPigliaTutto])),
    ]
    var decks: [J] = []
    for (name, table) in tables {
        for seed: UInt64 in 0..<30 {
            var rng = SeededGenerator(seed: seed)
            let deck = Rules.shuffledDeck(for: table, using: &rng)
            decks.append(.obj([("table", .str(name)), ("configuration", opt(table) { enc($0) }),
                               ("seed", .u64(seed)), ("deck", enc(deck)), ("after", .u64(rng.next()))]))
        }
    }
    var plain: [J] = []
    for seed: UInt64 in [3, 99, 12_345] {
        var rng = SeededGenerator(seed: seed)
        plain.append(.obj([("seed", .u64(seed)), ("deck", enc(Deck.shuffled(using: &rng)))]))
    }
    let stacked = Deck.stacked(table: [Card(.ace, of: .coins), Card(.two, of: .cups)],
                               deals: [[[Card(.three, of: .swords)], [Card(.four, of: .clubs)]],
                                       [[Card(.five, of: .coins)], [Card(.king, of: .cups)]]])
    return .obj([("standard", enc(Deck.standard)), ("decks", .arr(decks)), ("plain", .arr(plain)),
                 ("stacked", enc(stacked))])
}

func rankingFixture() -> J {
    let ratings = [-50, 0, 1, 99, 100, 250, 299, 300, 420, 599, 1_499, 1_500, 1_799, 1_800, 1_801, 1_899, 5_000,
                   12_000, Ranking.top, Ranking.top + 5]
    let standings: [J] = ratings.map { rating in
        let standing = Ranking.standing(for: rating)
        return .obj([("rating", .int(rating)), ("league", .int(standing.league.rawValue)),
                     ("division", .int(standing.division)), ("progress", .int(standing.progress)),
                     ("title", .str(standing.title)), ("step", .int(standing.step)),
                     ("points", opt(standing.points) { .int($0) }), ("swift", enc(standing))])
    }
    var points: [J] = []
    for won in [true, false] {
        for steps in -3...3 {
            for league in League.allCases {
                points.append(.arr([.bool(won), .int(steps), .int(league.rawValue),
                                    .int(Ranking.points(won: won, opponentAbove: steps, in: league))]))
            }
        }
    }
    let changeCases: [(Int, [Int], Bool, Int?, Int)] = [
        (100, [100, 100, 100], true, nil, 0), (100, [400], false, 400, 0), (100, [100, 100, 100], true, nil, 3),
        (600, [600], true, nil, 0), (1_799, [2_200], true, nil, 0), (2_200, [1_810], true, nil, 2),
        (900, [300, 1_500], true, nil, 7), (900, [1_500], false, 1_500, 4), (900, [], false, nil, 0),
        (0, [0], false, 0, 0), (1_000, [10, 20, 30], true, nil, 1),
    ]
    let changes: [J] = changeCases.map { rating, others, won, winner, streak in
        .obj([("rating", .int(rating)), ("others", .arr(others.map { .int($0) })), ("won", .bool(won)),
              ("winner", opt(winner) { .int($0) }), ("streak", .int(streak)),
              ("change", .int(Ranking.change(for: rating, others: others, won: won, winner: winner, streak: streak)))])
    }
    var house: [J] = []
    for step in -3...20 {
        for losses in -1...4 {
            house.append(.obj([("step", .int(step)), ("losses", .int(losses)),
                               ("strength", strengthJ(BotStrength.house(atStep: step, losing: losses)))]))
        }
    }
    let leagues: [J] = League.allCases.map { league in
        .obj([("league", .int(league.rawValue)), ("name", .str(league.name)), ("isForgiving", .bool(league.isForgiving)),
              ("hasDivisions", .bool(league.hasDivisions)), ("floor", .int(Ranking.floor(of: league))),
              ("house", strengthJ(BotStrength.house(in: league)))])
    }
    var houseRatings: [J] = []
    for step in -1...19 {
        for jitter in [0, 37, 99, 100, 250, -3, -101] {
            houseRatings.append(.arr([.int(step), .int(jitter), .int(Ranking.houseRating(atStep: step, jitter: jitter))]))
        }
    }
    let applyCases: [(Int, Int, Int)] = [(20, 290, 0), (-50, 310, 300), (25, Ranking.grandFloor - 10, 1_500),
                                         (-50, Ranking.grandFloor + 15, Ranking.grandFloor), (5_000_000, 0, 0), (-10, 5, 0)]
    let applied: [J] = applyCases.map { change, rating, floor in
        let result = Ranking.apply(change, to: rating, floor: floor)
        return .arr([.int(change), .int(rating), .int(floor), .int(result.rating), .int(result.floor)])
    }
    var houseChanges: [J] = []
    for won in [true, false] {
        for streak in [-1, 0, 3, 9] {
            for rating in [0, Ranking.grandFloor - 1, Ranking.grandFloor + 80] {
                houseChanges.append(.arr([.bool(won), .int(streak), .int(rating),
                                          .int(Ranking.houseChange(won: won, streak: streak, rating: rating))]))
            }
        }
    }
    let stepLists: [[Int]] = [[2, 13], [13, 2], [], [-4], [40], [Ranking.grandStep + 5], [0, 0, 7]]
    let houseSteps: [J] = stepLists.map { .arr([.arr($0.map { .int($0) }), .int(Ranking.houseStep(among: $0))]) }
    let levels: [J] = BotLevel.allCases.map { .obj([("level", .str($0.rawValue)), ("strength", strengthJ($0.strength))]) }
    let campioni: [J] = [(1, 300), (10, 1_200), (11, 1_200), (1, 299), (nil, 900)].map { place, points in
        .arr([opt(place) { .int($0) }, .int(points), .bool(Ranking.isCampione(place: place, points: points))])
    }
    return .obj([
        ("standings", .arr(standings)), ("points", .arr(points)), ("changes", .arr(changes)),
        ("house", .arr(house)), ("leagues", .arr(leagues)), ("houseRatings", .arr(houseRatings)),
        ("apply", .arr(applied)), ("houseChanges", .arr(houseChanges)), ("houseSteps", .arr(houseSteps)),
        ("levels", .arr(levels)), ("campioni", .arr(campioni)),
        ("streakBonus", .arr((-1...12).map { .int(Ranking.streakBonus(after: $0)) })),
        ("constants", .obj([("grandFloor", .int(Ranking.grandFloor)), ("grandStep", .int(Ranking.grandStep)),
                            ("top", .int(Ranking.top)), ("topStep", .int(BotStrength.topStep))])),
    ])
}
