import Foundation
import ScopaRewards

/// `-botRun 4` starts the lobby on a run of four wins against the bots, and `-botBest 7`
/// sets the best it is out to beat, so the Solo door can be looked at mid-run without
/// winning four games first. `-botRun 0 -botBest 7` is the door after a run ended.
extension DebugLaunch {
    static var plantedBotRun: BotRun? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        func number(_ flag: String) -> Int? {
            arguments.firstIndex(of: flag).flatMap { Int(arguments[safe: $0 + 1] ?? "") }
        }
        let wins = number("-botRun"), best = number("-botBest")
        guard wins != nil || best != nil else { return nil }
        let length = wins ?? 0
        return BotRun(wins: length, best: max(best ?? length, length), started: length > 0 ? UUID() : nil,
                      toBeat: best ?? 0)
        #else
        nil
        #endif
    }
}
