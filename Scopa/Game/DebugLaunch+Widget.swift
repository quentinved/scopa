import Foundation

/// The home screen widget, with no home screen to put it on: `simctl` cannot place one.
///
/// `-widgets` draws the widget's faces inside the app at their home screen sizes, from the
/// player's own snapshot, with today's deal both waiting and played. Pair it with `-rank 445`
/// for Silver II or `-rank 2140` for a Gran Maestro. `-widgetGift` puts up the parcel the
/// widget pays, as if one had just been placed; opening it pays for real, once per ledger.
extension DebugLaunch {
    static var showsWidgets: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-widgets")
        #else
        false
        #endif
    }

    /// `-widgetGift opened` puts the parcel up already open, as `-updateGift opened` does.
    static var widgetGift: UpdateGift? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-widgetGift") else { return nil }
        return arguments[safe: index + 1] == "opened" ? .opened : .update
        #else
        return nil
        #endif
    }
}
