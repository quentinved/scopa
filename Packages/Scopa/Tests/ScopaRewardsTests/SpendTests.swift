import Foundation
import Testing
@testable import ScopaRewards

private func wallet(holding amount: Denari) async throws -> Wallet {
    let wallet = Wallet(store: MemoryLedgerStore())
    try await wallet.grant(amount, note: "test", key: "test/start")
    return wallet
}

@Suite struct Spending {
    @Test func aPurchaseTakesItsPrice() async throws {
        let wallet = try await wallet(holding: 100)
        let purse = try await wallet.spend(60, note: "Campaign lives", key: "campaign/lives/a")
        #expect(purse.balance == 40)
        #expect(purse.keys.contains("campaign/lives/a"))
    }

    @Test func theSamePurchaseWrittenTwiceCostsOnce() async throws {
        let wallet = try await wallet(holding: 100)
        try await wallet.spend(60, note: "Booster", key: "booster/undo/a")
        let again = try await wallet.spend(60, note: "Booster", key: "booster/undo/a")
        #expect(again.balance == 40)
    }

    @Test func aShortPurseSaysByHowMuch() async throws {
        let wallet = try await wallet(holding: 50)
        await #expect(throws: PurchaseError.tooDear(short: 10)) {
            try await wallet.spend(60, note: "Booster", key: "booster/hint/a")
        }
        #expect(try await wallet.purse().balance == 50)
    }
}
