import SwiftUI

/// The light in the room, read off the player's clock: a cool clear morning, plain daylight,
/// the golden hour, a lamp lit for the evening, and the dim end of a late night.
///
/// A mood rather than a filter. Only the ground takes it: the cards, the chips and every
/// word sit over it in their own colours, so no hour costs a thing its legibility. Drawn
/// in the felt's own terms — tinted, warmed, shaded — never painted in a colour of its
/// own, so it suits every cloth as the tapis do.
enum TableHour: String, CaseIterable, Sendable {
    case morning
    case day
    case golden
    case evening
    case night

    /// Whether the table follows the clock at all. On unless switched off in the settings.
    static let stored = "tableFollowsHour"

    init(hour: Int) {
        switch hour {
        case 5..<10: self = .morning
        case 10..<16: self = .day
        case 16..<19: self = .golden
        case 19..<23: self = .evening
        default: self = .night
        }
    }

    /// The light at this moment, or at the hour `-hour` asks for.
    static func now(_ calendar: Calendar = .autoupdatingCurrent) -> TableHour {
        TableHour(hour: DebugLaunch.hour ?? calendar.component(.hour, from: .now))
    }
}

extension EnvironmentValues {
    /// Read by `TableGround`. Daylight, which is the ground exactly as it always was,
    /// wherever nothing has asked for the hour.
    @Entry var tableHour: TableHour = .day
}

/// The hour's light, laid over the cloth and its pattern inside the ground's baked
/// texture, so it costs one redraw when the hour changes and nothing at all in between.
///
/// Every stop is a fraction of the ground rather than a distance, so the lamp sits over
/// the cards on a phone, an iPad or either turned sideways.
struct HourLight: View {
    let hour: TableHour
    /// The cloth under it, whose own lit colour the lamp brings up.
    let felt: TableFelt

    var body: some View {
        switch hour {
        case .day: Color.clear
        case .morning: morning
        case .golden: golden
        case .evening: evening
        case .night: night
        }
    }

    /// Clear and a little cool: a pale sky in a window over the top of the cloth.
    private var morning: some View {
        ZStack {
            LinearGradient(colors: [Self.sky.opacity(0.4), Self.sky.opacity(0.12)],
                           startPoint: .top, endPoint: .bottom)
                .blendMode(.softLight)
            EllipticalGradient(colors: [.white.opacity(0.07), .clear],
                               center: UnitPoint(x: 0.3, y: 0.05), endRadiusFraction: 0.75)
        }
    }

    /// The sun low through a window on the left: amber raking across the near corner, the
    /// rest of the cloth left its own colour so a green or a blue never turns to mud.
    private var golden: some View {
        ZStack {
            EllipticalGradient(colors: [Self.amber.opacity(0.48), Self.amber.opacity(0.16), .clear],
                               center: UnitPoint(x: 0.08, y: 0.12), endRadiusFraction: 0.85)
                .blendMode(.softLight)
            EllipticalGradient(colors: [Self.amber.opacity(0.07), .clear],
                               center: UnitPoint(x: 0.1, y: 0.2), endRadiusFraction: 0.6)
        }
    }

    /// A lamp over the middle of the cloth: lit where the cards lie, falling off to the edges.
    /// Warm only under the lamp, and the pool brings the cloth's own colour up rather than
    /// painting it orange, which on a blue or a teal turns to khaki.
    private var evening: some View {
        ZStack {
            EllipticalGradient(colors: [Self.lamplight, .white], center: Self.lamp, endRadiusFraction: 0.55)
                .blendMode(.multiply)
            EllipticalGradient(colors: [felt.light.opacity(0.34), .clear],
                               center: Self.lamp, endRadiusFraction: 0.42)
            EllipticalGradient(colors: [Self.flame.opacity(0.06), .clear],
                               center: Self.lamp, endRadiusFraction: 0.3)
            EllipticalGradient(colors: [.clear, .black.opacity(0.32)],
                               center: Self.lamp, startRadiusFraction: 0.16, endRadiusFraction: 0.62)
        }
    }

    /// Late: the room gone dim round the one lamp still on.
    private var night: some View {
        ZStack {
            Self.moonlight.blendMode(.multiply)
            EllipticalGradient(colors: [felt.light.opacity(0.18), .clear],
                               center: Self.lamp, endRadiusFraction: 0.34)
            EllipticalGradient(colors: [Self.flame.opacity(0.04), .clear],
                               center: Self.lamp, endRadiusFraction: 0.34)
            EllipticalGradient(colors: [.clear, .black.opacity(0.4)],
                               center: Self.lamp, startRadiusFraction: 0.1, endRadiusFraction: 0.58)
        }
    }

    /// Where the lamp hangs: over the cards rather than the middle of the screen.
    private static let lamp = UnitPoint(x: 0.5, y: 0.44)
    private static let sky = Color(red: 0.62, green: 0.79, blue: 1.0)
    private static let amber = Color(red: 1.0, green: 0.66, blue: 0.36)
    private static let flame = Color(red: 1.0, green: 0.76, blue: 0.44)
    /// What the lamp does to the cloth under it, multiplied over it: the blue drained a little.
    private static let lamplight = Color(red: 1.0, green: 0.93, blue: 0.82)
    /// The same once most of the lights are out: dimmer all round, the shadows cooler.
    private static let moonlight = Color(red: 0.74, green: 0.76, blue: 0.86)
}

/// Works the hour out when the view appears and each time the app comes back to the front,
/// and hands it to every ground underneath. Nothing ticks in between: a table played
/// through sunset keeps its afternoon until the player next looks away and back.
private struct FollowsTheHour: ViewModifier {
    /// The hour a table is set at whatever the clock says, as a campaign table may be.
    let fixed: TableHour?
    @AppStorage(TableHour.stored) private var isOn = true
    @Environment(\.scenePhase) private var scenePhase
    @State private var hour = TableHour.now()

    func body(content: Content) -> some View {
        content
            .environment(\.tableHour, isOn ? fixed ?? hour : .day)
            .onAppear { hour = .now() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { hour = .now() }
            }
    }
}

extension View {
    /// Lights every `TableGround` under this view for the hour on the player's clock, or
    /// for `fixed` when the table is set at an hour of its own. Daylight either way once the
    /// settings turn the hour off.
    func followsTheHour(_ fixed: TableHour? = nil) -> some View { modifier(FollowsTheHour(fixed: fixed)) }
}
