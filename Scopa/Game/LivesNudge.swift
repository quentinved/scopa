import os
import SwiftUI
import ScopaCore
import ScopaRewards
import UserNotifications

/// The one knock the campaign's lives make: when all five are back, the table the road has
/// reached is named, so there is somewhere to come back to. Planned again whenever the lives
/// change, and only ever through `Reminders`: its switch on, its permission granted. Never
/// asked for here; the out-of-lives sheet offers Reminders' own question at most.
struct LivesNudge: Hashable {
    /// When the last life is back. Nil at five, which takes the knock away.
    let fullAt: Date?
    let isOn: Bool
    let opponent: String
    let place: String
    let locale: Locale
}

extension Reminders {
    /// Apart from the daily knocks, so `plan()` leaves it standing when it plans the week again.
    static let livesID = "campaign/lives"

    func planLivesBack(_ nudge: LivesNudge) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.livesID])
        guard isOn, let full = nudge.fullAt, full > .now else { return }
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        let fire = Self.daytime(full)
        let content = UNMutableNotificationContent()
        content.title = String(localized: "All five lives are back", locale: nudge.locale)
        content.body = String(localized: "\(nudge.place): \(nudge.opponent) is keeping your chair warm.", locale: nudge.locale)
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, fire.timeIntervalSinceNow), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: Self.livesID, content: content, trigger: trigger))
        let when = fire.formatted(date: .abbreviated, time: .shortened)
        Log.reminders.info("\(when, privacy: .public) \(content.title, privacy: .public) | \(content.body, privacy: .public)")
    }

    /// Kept to the daily knocks' hours: lives back in the night wait for the morning's first.
    static func daytime(_ date: Date, calendar: Calendar = .current) -> Date {
        let hour = calendar.component(.hour, from: date)
        guard !NudgePlanner.hours.contains(hour) else { return date }
        let day = hour > NudgePlanner.hours.upperBound ? calendar.date(byAdding: .day, value: 1, to: date) ?? date : date
        return calendar.date(bySettingHour: NudgePlanner.hours.lowerBound, minute: 0, second: 0, of: day) ?? date
    }
}

extension View {
    /// Keeps the lives' knock planned for whenever they are all back. From the top of the app,
    /// where the reminders live, so a life lost at the table plans it as surely as the map.
    func campaignLivesNudge(store: TableStore, reminders: Reminders) -> some View {
        modifier(LivesNudgeKeeper(store: store, reminders: reminders))
    }
}

private struct LivesNudgeKeeper: ViewModifier {
    let store: TableStore
    let reminders: Reminders

    /// Who sits at the table the road has reached: at a torneo, whoever its run has got to.
    private var nudge: LivesNudge {
        let book = store.campaignBook
        let stage = book.current
        return LivesNudge(fullAt: store.campaignLives.fullAt, isOn: reminders.isOn,
                          opponent: stage.rival(at: book.run(at: stage).game).opponent, place: stage.place,
                          locale: store.language.locale ?? .autoupdatingCurrent)
    }

    func body(content: Content) -> some View {
        content.task(id: nudge) { await reminders.planLivesBack(nudge) }
    }
}
