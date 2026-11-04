import Foundation
import ScopaRewards

/// Today's card in the lobby. The deal draws it into the album as its summary appears, and
/// the lobby holds it face down until it is tapped open: the table is left first, and the
/// card is a thing waiting at home rather than one more screen on the way out of a game.
extension TableStore {
    /// The card to turn over, if one is waiting: the one today's deal just drew, or a lost
    /// deal's card still undrawn because Scopa was closed before its odds were picked. That
    /// one is read off the ledger, so it outlives the app being shut.
    func dailyCardWaiting(in purse: Purse) -> DailyGift? {
        if let waitingDailyCard, waitingDailyCard.day == today { return waitingDailyCard }
        guard let result = dailyBook.result(for: today), !result.won,
              !purse.keys.contains(DailyCard.cardKey(day: today)) else { return nil }
        return DailyGift(card: nil, won: false, pack: nil, days: dailyBook.streak(endingOn: today),
                         day: today, isUndrawn: true)
    }

    /// Turned over: the lobby's line goes back to the deal and its puzzle.
    func openedDailyCard() { waitingDailyCard = nil }
}
