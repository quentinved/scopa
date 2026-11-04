import Foundation

/// `-hour 21` lights the table as it is at nine in the evening, whatever the clock says, so
/// each of its moods can be looked at, and shot, at any time of day. Pair it with `-tapis`
/// and `-tableFelt notte` to judge a light on another cloth.
extension DebugLaunch {
    static var hour: Int? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.firstIndex(of: "-hour")
            .flatMap { Int(arguments[safe: $0 + 1] ?? "") }
            .map { ($0 % 24 + 24) % 24 }
        #else
        nil
        #endif
    }
}
