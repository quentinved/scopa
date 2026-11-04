import Foundation
import ScopaCore

/// What Cirulla declared at one deal, as the table tells it: who, what and the cards shown,
/// in the order the seats play. Its own identity, so the same hand dealt twice is told twice.
struct TableDeclarations: Equatable, Identifiable {
    struct Call: Equatable {
        let seat: Int
        let name: String
        let call: Declaration
        let cards: [Card]
    }

    let id = UUID()
    let calls: [Call]
    /// Dealt after the move that emptied the hands, which lands first and has the deal's banner after it.
    let afterAPlay: Bool

    init(_ calls: [(seat: Int, name: String, call: Declaration, cards: [Card])], afterAPlay: Bool) {
        self.calls = calls.map { Call(seat: $0.seat, name: $0.name, call: $0.call, cards: $0.cards) }
        self.afterAPlay = afterAPlay
    }
}
