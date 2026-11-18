import SwiftUI
import ScopaCore
import ScopaRewards

/// The lobby's two ways to sit down: a card for each answer to who is at the table, named
/// at its top and split into two equal tiles. Campaign and Quick game under Solo, Online
/// and Play with friends under Multiplayer.
///
/// The second way into each card was a line under a hairline once, then a bordered button
/// under the card's own big door. Either way one of the two read as a footnote to the
/// other. Side by side at the same size, the four read as what they are: four buttons.
struct PlayCard<Tiles: View>: View {
    @Environment(\.lift) private var lift
    let section: DoorSection
    var tint: Color? = nil
    /// The league whose edge the card wears. Nil for a card with no grade behind it.
    var league: Int? = nil
    @ViewBuilder var tiles: Tiles

    var body: some View {
        VStack(alignment: .leading, spacing: 9 * lift) {
            section.padding(.leading, 5 * lift)
            HStack(spacing: 9 * lift) { tiles }
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10 * lift)
        .padding(.top, 12 * lift)
        .padding(.bottom, 10 * lift)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(radius: GlassRadius.panel, tint: tint, hairline: league == nil)
        .overlay {
            if let league {
                LeagueRim(shape: RoundedRectangle(cornerRadius: GlassRadius.panel, style: .continuous),
                          league: league, weight: lift)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: league)
    }
}

/// Who sits at a card's table, named at its top: Solo, Multiplayer.
///
/// It stood over each card as a caption once, and read as a heading for the page rather
/// than the name of the card under it.
struct DoorSection: View {
    @Environment(\.lift) private var lift
    let title: LocalizedStringKey
    let symbol: String

    var body: some View {
        HStack(spacing: 6 * lift) {
            Image(systemName: symbol)
                .font(.system(size: 10.5 * lift, weight: .bold))
            Text(title)
                .textCase(.uppercase)
                .font(.system(size: 11.5 * lift, weight: .heavy))
                .tracking(1.5)
                .lineLimit(1)
        }
        .foregroundStyle(Palette.onTable.opacity(0.72))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One way to play, as half a card: its mark and what a tap does across the top, then its
/// name, then a line or two on what is behind it or riding on it.
struct DoorTile<Mark: View, Lines: View>: View {
    @Environment(\.lift) private var lift
    let title: LocalizedStringKey
    /// Opens a sheet of choices rather than a table: a chevron in the disc, not the play mark.
    var opens = false
    /// Kept clear at the foot for a control laid over the tile, the quick game's table size.
    var footRoom: CGFloat = 0
    let action: () -> Void
    @ViewBuilder var mark: Mark
    @ViewBuilder var lines: Lines

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 9 * lift) {
                HStack(spacing: 6 * lift) {
                    mark
                    Spacer(minLength: 4 * lift)
                    disc
                }
                VStack(alignment: .leading, spacing: 3 * lift) {
                    Text(title)
                        .font(.system(size: 16 * lift, weight: .bold))
                        .foregroundStyle(Palette.onTable)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    lines
                }
                Spacer(minLength: footRoom)
            }
            .padding(10 * lift)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { DoorTilePlate() }
            .contentShape(.rect(cornerRadius: GlassRadius.control))
        }
        .buttonStyle(DoorPress())
    }

    private var disc: some View {
        Image(systemName: opens ? "chevron.right" : "play.fill")
            .font(.system(size: (opens ? 12.5 : 11) * lift, weight: .heavy))
            .foregroundStyle(Palette.ink)
            // The play mark's weight sits left of its frame.
            .offset(x: opens ? 0.5 * lift : 1 * lift)
            .frame(width: 30 * lift, height: 30 * lift)
            .background { Circle().fill(Palette.goldSheen) }
            .accessibilityHidden(true)
    }
}

/// One of a tile's lines, in one of three voices: the strong one for a grade or a place,
/// gold for a figure, soft for what is behind the tile.
struct TileLine: View {
    enum Tone { case strong, gold, soft }

    @Environment(\.lift) private var lift
    let text: Text
    var tone: Tone = .soft
    var lines = 1

    init(_ text: Text, tone: Tone = .soft, lines: Int = 1) {
        self.text = text
        self.tone = tone
        self.lines = lines
    }

    var body: some View {
        text
            .font(.system(size: (tone == .strong ? 11 : 11.5) * lift, weight: tone == .soft ? .medium : .bold))
            .tracking(tone == .strong ? 1.1 : 0)
            .textCase(tone == .strong ? .uppercase : nil)
            .foregroundStyle(color)
            .monospacedDigit()
            .lineLimit(lines)
            .minimumScaleFactor(0.75)
            .fixedSize(horizontal: false, vertical: lines > 1)
    }

    private var color: Color {
        switch tone {
        case .strong: Palette.onTable
        case .gold: Palette.goldLight.opacity(0.95)
        case .soft: Palette.onTableSoft
        }
    }
}

/// The plate a tile stands on: darker than its card, edged in gold, so it reads as a thing
/// to press and not as a line of the card.
struct DoorTilePlate: View {
    var body: some View {
        RoundedRectangle(cornerRadius: GlassRadius.control, style: .continuous)
            .fill(Palette.ink.opacity(0.26))
            .overlay {
                RoundedRectangle(cornerRadius: GlassRadius.control, style: .continuous)
                    .strokeBorder(Palette.goldLight.opacity(0.42), lineWidth: 1)
            }
    }
}

/// The press the glass has none of, as the app's filled and outlined buttons press.
struct DoorPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: What each tile says

/// Where the road has got to, or where it starts, with the road drawn between the two.
struct CampaignLines: View {
    @Environment(\.lift) private var lift
    let book: CampaignBook

    var body: some View {
        let started = book.totalStars > 0
        let stage = started ? book.current : Campaign.stages[0]
        VStack(alignment: .leading, spacing: 5 * lift) {
            TileLine(started ? Text("Stage \(stage.number) · \(stage.region.title)") : Text("A journey through Italy"))
            RoadMotif().frame(height: 12 * lift).padding(.trailing, 6 * lift)
            TileLine(started ? Text("\(book.totalStars) of \(CampaignBook.maxStars) stars")
                             : Text("Stage \(stage.number) · \(stage.region.title)"), tone: .gold)
        }
    }
}

/// What a quick game has riding on it: the run against the bots and what the next win adds,
/// or, between runs, who the game is against and the run to beat.
struct BotRunLines: View {
    let run: BotRun
    let level: BotLevel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if run.wins > 0 {
                TileLine(Text("\(run.wins) wins in a row"), tone: .gold)
                TileLine(run.toNextPack == 1 ? Text("Next win: a pack") : Text("Next win +\(run.nextBonus(level).coins)"))
            } else {
                TileLine(Text("Against the bots"))
                TileLine(run.best >= BotRun.named ? Text("Best run \(run.best)") : Text("Runs pay more"), tone: .gold)
            }
        }
        .animation(.snappy, value: run.wins)
    }
}

/// The league in the house voice and how far through the division it is, or, before a
/// ranked game, who the table is for.
struct OnlineLines: View {
    @Environment(\.lift) private var lift
    @Environment(\.locale) private var locale
    let rank: Ladder.RankAnswer?

    /// A new season answers no games, but the league it kept is still there in the rating:
    /// read on games alone, a Gran Maestro opened the month as unranked.
    static func played(_ rank: Ladder.RankAnswer?) -> Bool { (rank?.games ?? 0) > 0 || (rank?.rating ?? 0) > 0 }
    /// Nil until a ranked game has actually been played: an unranked card must not wear
    /// bronze, which is a grade somebody earned.
    static func league(_ rank: Ladder.RankAnswer?) -> Int? { played(rank) ? rank?.standing.league : nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 4 * lift) {
            if let rank, Self.played(rank) {
                TileLine(Text(verbatim: rank.standing.leagueTitle(locale: locale)), tone: .strong)
                LeagueBar(metal: LeagueMetal.league(rank.standing.league), progress: progress(rank), width: 96)
                TileLine(Text(verbatim: climb(rank)), tone: .gold)
            } else {
                TileLine(Text("No league yet"), tone: .strong)
                TileLine(Text("Real players at your level"), lines: 2)
            }
        }
    }

    /// How far through the division, or towards Gran Maestro's next stop, as the road reads it.
    private func progress(_ rank: Ladder.RankAnswer) -> Double {
        if let next = GrandGifts.next(after: rank.rating) {
            return 1 - Double(next.points) / Double(GrandGifts.stride)
        }
        return Double(Ranking.standing(for: rank.rating).progress) / Double(Ranking.pointsPerDivision)
    }

    /// What the next game is for: the next division, or in Gran Maestro the points and the
    /// place, and the title where it has been won.
    private func climb(_ rank: Ladder.RankAnswer) -> String {
        guard let line = rank.grandLine(locale: locale) else { return Ranking.climb(from: rank.rating, locale: locale) }
        return rank.isCampione ? "\(line) · Campione" : line
    }
}

/// The table a quick game deals, as a small gold chip at the foot of its tile: a tap turns
/// it to the next size round. It only changes the size, and the tile around it deals, so a
/// thumb reaching for a four-hander never starts a two-hander by mistake. The pick is kept,
/// so the table played most is the one waiting.
struct QuickTableChip: View {
    @Environment(\.lift) private var lift
    @Binding var table: QuickTable

    var body: some View {
        Button {
            let all = QuickTable.allCases
            table = all[((all.firstIndex(of: table) ?? 0) + 1) % all.count]
            Audio.shared.play(.tap)
        } label: {
            HStack(spacing: 5 * lift) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 10 * lift, weight: .semibold))
                Text(verbatim: table.pillLabel)
                    .font(.system(size: 12.5 * lift, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8.5 * lift, weight: .bold))
                    .opacity(0.7)
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 10 * lift)
            .frame(height: 26 * lift)
            .background { Capsule().fill(Palette.goldSheen) }
            .contentShape(.capsule)
        }
        .buttonStyle(DoorPress())
        .accessibilityLabel(table.spokenLabel)
        .accessibilityHint(Text("Changes how many sit at a quick game"))
        .animation(.snappy(duration: 0.25), value: table)
    }
}

/// A road drawn across the campaign's tile: a dotted line winding between stops, the first
/// ones passed in gold, the next one ringed, and a pennant at the far end. Still, by design.
struct RoadMotif: View {
    @Environment(\.lift) private var lift

    /// Where the stops sit, as fractions of the frame, left to right.
    private static let stops: [CGPoint] = [.init(x: 0.06, y: 0.78), .init(x: 0.34, y: 0.38),
                                           .init(x: 0.62, y: 0.70), .init(x: 0.9, y: 0.28)]

    var body: some View {
        GeometryReader { proxy in
            let points = Self.stops.map { CGPoint(x: $0.x * proxy.size.width, y: $0.y * proxy.size.height) }
            ZStack {
                road(through: points)
                    .stroke(Palette.cream.opacity(0.55),
                            style: StrokeStyle(lineWidth: 2 * lift, lineCap: .round, dash: [0.1, 5 * lift]))
                ForEach(points.indices.dropLast(), id: \.self) { index in
                    stop(passed: index < 2).position(points[index])
                }
                Image(systemName: "flag.fill")
                    .font(.system(size: 11 * lift, weight: .bold))
                    .foregroundStyle(Palette.terracotta)
                    .position(x: points[3].x + 3 * lift, y: points[3].y - 5 * lift)
            }
        }
        .accessibilityHidden(true)
    }

    /// A gentle curve through every stop: each leg bends through the midpoint's level.
    private func road(through points: [CGPoint]) -> Path {
        Path { path in
            path.move(to: points[0])
            for (from, to) in zip(points, points.dropFirst()) {
                let mid = (from.x + to.x) / 2
                path.addCurve(to: to, control1: CGPoint(x: mid, y: from.y), control2: CGPoint(x: mid, y: to.y))
            }
        }
    }

    private func stop(passed: Bool) -> some View {
        Circle()
            .fill(passed ? AnyShapeStyle(Palette.goldSheen) : AnyShapeStyle(Palette.ink.opacity(0.35)))
            .overlay { Circle().strokeBorder(passed ? Palette.goldDeep : Palette.goldLight, lineWidth: 1.5 * lift) }
            .frame(width: 9 * lift, height: 9 * lift)
    }
}

#Preview("The two cards") {
    @Previewable @State var table = QuickTable.two
    VStack(spacing: 12) {
        PlayCard(section: DoorSection(title: "Solo", symbol: "person.fill"), tint: Palette.seaGlaze.opacity(0.55)) {
            DoorTile(title: "Campaign", action: {}) {
                CampaignSeal(size: 34)
            } lines: {
                CampaignLines(book: CampaignBook())
            }
            DoorTile(title: "Quick game", footRoom: 30, action: {}) {
                HStack(spacing: 6) {
                    BotFace(tint: Palette.goldLight, size: 30)
                    RunFlames(count: 3, catches: true)
                }
            } lines: {
                BotRunLines(run: BotRun(wins: 3, best: 5), level: .normal)
            }
            .overlay(alignment: .bottomLeading) { QuickTableChip(table: $table).padding(10) }
        }
        PlayCard(section: DoorSection(title: "Multiplayer", symbol: "person.3.fill")) {
            DoorTile(title: "Online", action: {}) {
                LeagueMedal(league: 0, size: 34).opacity(0.5).grayscale(0.8)
            } lines: {
                OnlineLines(rank: nil)
            }
            DoorTile(title: "Play with friends", opens: true, action: {}) {
                Image(systemName: "person.2.fill").foregroundStyle(Palette.goldLight)
            } lines: {
                TileLine(Text("A code, nearby, or this phone"), lines: 2)
            }
        }
    }
    .padding(20)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background { TableGround() }
}
