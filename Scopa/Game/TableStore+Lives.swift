import SwiftUI
import ScopaCore
import ScopaRewards

/// The campaign's lives at the table: what walking out of a game costs, and the words the
/// leave dialog says it in. See `CampaignLives`.
extension TableStore {
    /// You have laid a card in this game. Until then a walk-out is a game never played: a
    /// table opened by mistake, or a hand you did not like the look of, costs nothing.
    var campaignGameHasStarted: Bool {
        guard let view, !view.isFinished else { return false }
        return view.roundNumber > 1 || view.handNumber > 1 || view.hand.count < view.configuration.handSize
    }

    /// Walking out now would take a life: a campaign game under way, away from Liguria, with
    /// a life to take.
    var walkOutCostsLife: Bool {
        guard let campaignStage, CampaignLives.costs(at: campaignStage) else { return false }
        return campaignGameHasStarted && campaignLives.count(at: .now) > 0
    }

    /// The leave dialog's button and its line, when walking out costs a life. Nil otherwise.
    var campaignWalkOut: (action: LocalizedStringKey, cost: LocalizedStringKey)? {
        guard walkOutCostsLife else { return nil }
        let left = campaignLives.count(at: .now) - 1
        return ("Leave, and lose a life",
                "A campaign game left halfway counts as lost and takes a life, leaving you \(left) of \(CampaignLives.most). They grow back on their own, one every 20 minutes.")
    }

    /// The X at a campaign table, confirmed: the life the dialog named goes. Called from the
    /// dialog alone, so a table left for any other reason, an invitation said yes to, say,
    /// never takes one.
    func chargeWalkOut() {
        guard walkOutCostsLife, let campaignStage else { return }
        campaignLives.spend(for: tally?.gameID ?? UUID(), at: campaignStage)
        campaignLives.forgetLoss()
    }
}
