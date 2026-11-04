import Foundation

/// The campaign lives' launch flags, listed with the rest in `DebugLaunch+Campaign`'s header.
extension DebugLaunch {
    /// `-lives 2`: that many lives, the next twelve and a half minutes off. Memory only.
    static var lives: Int? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.firstIndex(of: "-lives").flatMap { Int(arguments[safe: $0 + 1] ?? "") }
        #else
        nil
        #endif
    }

    enum LivesSheetShown { case plain, bags, boosters }

    /// `-livesSheet` opens the lives sheet over the map; `-livesSheet bags` with the bags of
    /// denari already out, priced in sample euros, for a purse set short with `-purse 20`;
    /// `-livesSheet boosters` scrolled down to the boosters, as their half of the pill opens it.
    static var livesSheet: LivesSheetShown? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-livesSheet") else { return nil }
        switch arguments[safe: index + 1] {
        case "bags": return .bags
        case "boosters": return .boosters
        default: return .plain
        }
        #else
        nil
        #endif
    }

    /// `-lifeOffer`: the summary's offer to keep a life, up over the table `-campaignPlay`
    /// sits at without waiting for a loss, so its look can be checked.
    static var showsLifeOffer: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-lifeOffer")
        #else
        false
        #endif
    }

    @MainActor
    static func applyLives(to store: TableStore) {
        #if DEBUG
        if let count = lives { store.campaignLives.pretend(count: count) }
        if showsLifeOffer { store.campaignLives.pretendLoss(UUID()) }
        if livesSheet != nil { store.campaignBook.showsMap = true }
        #endif
    }
}
