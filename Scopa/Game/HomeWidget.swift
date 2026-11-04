import Foundation
import os
import ScopaRewards
import SwiftUI
import WidgetKit

/// The home screen widget, from the app's side: what it is told, and the gift for putting
/// one on a screen. The widget itself is in `ScopaWidget`, and what the two share in
/// `Scopa/Widget`.
enum HomeWidget {
    /// Paid once per player, the first time WidgetKit says a Scopa widget is on a screen.
    /// Keyed in the ledger like a release's gift, so whichever device sees it first pays it.
    static let gift = ReleaseGift(key: "gift/widget", denari: 500)

    private static let placedKey = "widget.placed"

    /// Whether this phone has ever seen a Scopa widget placed. The gift is owed from then
    /// on, until the ledger has it, even if the widget is taken off again before it is opened.
    static var wasPlaced: Bool { UserDefaults.standard.bool(forKey: placedKey) }

    /// Asks WidgetKit whether one is on a screen now. One question to the system each time
    /// the lobby comes back to the front, and none at all once seen or once paid.
    static func look(paid: Set<String>) async {
        guard !wasPlaced, !paid.contains(gift.key) else { return }
        guard await placedKinds().contains(WidgetSnapshot.kind) else { return }
        UserDefaults.standard.set(true, forKey: placedKey)
    }

    /// The kinds of every Scopa widget on a screen. The async form is iOS 18's; this one is
    /// iOS 17's, and answers off the main thread, so nothing here may assume the main actor.
    private nonisolated static func placedKinds() async -> [String] {
        await withCheckedContinuation { done in
            WidgetCenter.shared.getCurrentConfigurations { result in
                done.resume(returning: (try? result.get())?.map(\.kind) ?? [])
            }
        }
    }

    /// The bytes last written, so an unchanged snapshot reloads nothing.
    private static var written: Data?

    /// Writes the snapshot where the widget reads it, and asks WidgetKit for fresh timelines,
    /// only when something in it has changed since the last write, this launch or before.
    static func publish(_ snapshot: WidgetSnapshot) {
        guard let data = snapshot.encoded, data != written, let url = WidgetSnapshot.url else { return }
        defer { written = data }
        if written == nil, (try? Data(contentsOf: url)) == data { return }
        do {
            try data.write(to: url, options: .atomic)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            Log.widget.error("The widget's snapshot was not written: \(String(describing: error), privacy: .public)")
        }
    }
}

extension WidgetSnapshot {
    /// What the store has to tell the widget, once today's deal book has been read: before
    /// then an empty book would be written over a real one.
    @MainActor init?(store: TableStore) {
        guard store.dailyBook.isLoaded else { return nil }
        let rank = store.rank
        let last = store.dailyBook.results.last
        self.init(name: store.playerName, rating: rank?.rating,
                  season: rank?.season ?? Season.name(of: .now),
                  seasonEnds: rank?.seasonEnds ?? Season.end(after: .now),
                  deal: last.map { Deal(day: $0.day, margin: $0.margin, rank: $0.rank, played: $0.played) },
                  language: store.language.locale?.identifier)
    }
}

extension View {
    /// Keeps the widget told whenever the name, the league or today's deal changes.
    func homeWidgetFeed(_ store: TableStore) -> some View {
        modifier(HomeWidgetFeed(store: store))
    }
}

/// Reads the snapshot off the store in its body, so it is worked out again only when one of
/// the things in it moves, and written only when the result differs.
private struct HomeWidgetFeed: ViewModifier {
    let store: TableStore

    func body(content: Content) -> some View {
        content.onChange(of: WidgetSnapshot(store: store), initial: true) { _, snapshot in
            if let snapshot { HomeWidget.publish(snapshot) }
        }
    }
}
