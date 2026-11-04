import Foundation
import SwiftUI
import UIKit
import ScopaCore
import ScopaRewards

/// A rare game's last summary, with its postcard offered, on a simulator that has played
/// nothing.
///
/// `-postcard rimonta` opens the summary of a sample game that made that moment: `raffica`,
/// `senzaStoria`, `rimonta`, `granNapola`, `saluti` or `promozione`. `-postcardPNG /some/dir`
/// also writes every moment's postcard there as `postcard-<moment>-<language>.png`, drawn
/// in what the player has on; `-postcardDeck maiolica` draws it in that deck instead, and
/// `-tapis` and the felt pick work as they do on the table.
extension DebugLaunch {
    static var postcardMoment: String? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-postcard") else { return postcardFolder == nil ? nil : "raffica" }
        return arguments[safe: index + 1].flatMap { $0.hasPrefix("-") ? nil : $0 } ?? "raffica"
        #else
        nil
        #endif
    }

    static var postcardFolder: String? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.firstIndex(of: "-postcardPNG").flatMap { arguments[safe: $0 + 1] }
        #else
        nil
        #endif
    }

    static var postcardDeck: CardStyle? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.firstIndex(of: "-postcardDeck")
            .flatMap { arguments[safe: $0 + 1] }
            .flatMap(CardStyle.init(rawValue:))
        #else
        nil
        #endif
    }
}

#if DEBUG
/// One sample game per moment, each at a table the moment could have come from.
enum PostcardSample {
    static let names = ["raffica", "senzaStoria", "rimonta", "granNapola", "saluti", "promozione"]

    private static var today: Date { Calendar.current.startOfDay(for: .now) }

    static func postcard(_ name: String) -> Postcard {
        switch name {
        case "senzaStoria":
            card(.senzaStoria, against: "Lucas", 11, 1, cards: [.settebello, Card(.seven, of: .cups),
                                                                 Card(.seven, of: .swords), Card(.six, of: .clubs)])
        case "rimonta":
            card(.rimonta(behind: 6), against: "Giulia", 12, 10,
                 cards: [Card(.knight, of: .cups), Card(.four, of: .coins), Card(.five, of: .swords)])
        case "granNapola": napola
        case "saluti":
            card(.saluti(.liguria), against: "Hugo", 7, 3, place: "Portovenere",
                 cards: [Card(.king, of: .cups), Card(.king, of: .swords)])
        case "promozione":
            card(.promozione(.gold), against: "Aurora", 11, 9,
                 cards: [Card(.six, of: .coins), Card(.two, of: .clubs), Card(.four, of: .cups)])
        default:
            card(.raffica(sweeps: 4), against: "Hugo", 11, 6,
                 cards: [Card(.seven, of: .cups), Card(.five, of: .swords), Card(.king, of: .clubs),
                         Card(.three, of: .coins)])
        }
    }

    private static func card(_ moment: PostcardMoment, against name: String, _ mine: Int, _ theirs: Int,
                             place: String? = nil, cards: [Card]) -> Postcard {
        Postcard(moment: moment,
                 lines: [.init(name: "Quentin", score: mine, isYours: true),
                         .init(name: name, score: theirs, isYours: false)],
                 cards: cards, signature: "Quentin", date: today, place: place)
    }

    /// A table of four, Marco beside you, with Re bello and the napola in play.
    private static var napola: Postcard {
        Postcard(moment: .granNapola(length: 7),
                 lines: [.init(name: "Quentin + Marco", score: 16, isYours: true),
                         .init(name: "Giulia + Lucas", score: 9, isYours: false)],
                 cards: Rank.allCases.prefix(7).map { Card($0, of: .coins) }, signature: "Quentin", date: today)
    }

    /// Every moment's postcard, written out for looking at.
    @MainActor
    static func write(to folder: String, look: PostcardLook, locale: Locale) {
        let language = locale.language.languageCode?.identifier ?? "en"
        for name in names {
            let image = PostcardPrint.image(of: postcard(name), look: look, locale: locale)
            guard let data = image?.pngData() else { continue }
            try? data.write(to: URL(fileURLWithPath: folder).appendingPathComponent("postcard-\(name)-\(language).png"))
        }
    }
}

/// The last summary of the sample game, for `-postcard`.
struct PostcardRehearsal: View {
    let name: String

    @Environment(\.locale) private var locale
    @Environment(\.postcardLook) private var worn

    private var look: PostcardLook {
        var look = worn
        if let deck = DebugLaunch.postcardDeck { look.theme = CardTheme(style: deck, skin: look.theme.skin) }
        return look
    }

    var body: some View {
        ZStack {
            TableGround().ignoresSafeArea()
            if let view = Self.view(for: PostcardSample.postcard(name)) {
                RoundSummary(score: nil, view: view, home: 0, showsAction: true,
                             caption: String(localized: "Game over", locale: locale),
                             title: String(localized: "You win!", locale: locale), isFinal: true,
                             earnings: [PayoutLine(Award(.wonGame), locale: locale)],
                             postcard: PostcardSample.postcard(name), again: {}) {}
            }
        }
        .environment(\.cardTheme, look.theme)
        .task {
            guard let folder = DebugLaunch.postcardFolder else { return }
            PostcardSample.write(to: folder, look: look, locale: locale)
        }
    }

    /// A finished table matching the sample's score lines, one chair a side.
    private static func view(for postcard: Postcard) -> PlayerView? {
        let players = postcard.lines.enumerated().map {
            Player(id: PlayerID(rawValue: "seat-\($0.offset)"), name: $0.element.name)
        }
        guard let configuration = try? GameConfiguration(players: players) else { return nil }
        let scores = postcard.lines.map(\.score)
        return PlayerView(seat: 0, hand: [], table: [], opponents: [], stockCount: 0, captureCounts: [0, 0],
                          scope: [0, 0], scores: scores, turnSeat: nil, phase: .finished(winnerSide: 0),
                          roundNumber: 4, configuration: configuration)
    }
}
#endif
