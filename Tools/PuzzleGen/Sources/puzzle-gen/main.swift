import Foundation

// Usage: [KEEP=yyyy-mm-dd] puzzle-gen [games] [output.json]
// Plays `games` seeded bot games, keeps every last-deal position that makes a puzzle, and
// writes a year of them, one a day from the first Monday; with KEEP, the days before it are
// carried over from the file as they were. Without an output, prints the counts only.

let arguments = CommandLine.arguments
let games = arguments.count > 1 ? Int(arguments[1])! : 4000
let output = arguments.count > 2 ? URL(fileURLWithPath: arguments[2]) : nil

let started = Date()
let positions = Harvest.positions(games: games, seed: 0x5C0_9A_2026)
print("\(positions.count) last-deal positions from \(games) games in \(Int(Date().timeIntervalSince(started)))s")
let candidates = parallelMap(positions, Candidate.find).compactMap { $0 }
print("\(candidates.count) puzzles in \(Int(Date().timeIntervalSince(started)))s")
Report.print(candidates)

if let output {
    let keep = try Keep.read(output, before: ProcessInfo.processInfo.environment["KEEP"])
    if let from = keep.from { print("Keeping \(keep.lines.count) days before \(from) as they were") }
    let year = Year.days(from: candidates, keep: keep)
    let problems = parallelMap(year) { day in Verify.problem(with: day.candidate).map { "\(day.date): \($0)" } }
    guard problems.allSatisfy({ $0 == nil }) else { fatalError(problems.compactMap { $0 }.joined(separator: "\n")) }
    print("Every day checked again from scratch")
    try Output.write(year, keeping: keep, to: output)
    Report.print(year: year)
    // SHOW_DAYS=7 prints the first week as it was written, to be checked by hand.
    let days = ProcessInfo.processInfo.environment["SHOW_DAYS"].flatMap(Int.init) ?? 0
    for day in year.prefix(days) { print("\(day.date) level \(day.level)\n" + Report.describe(day.candidate)) }
    print("Wrote \(keep.lines.count + year.count) days to \(output.path) in \(Int(Date().timeIntervalSince(started)))s")
}

// SHOW=3 prints three puzzles of each length, to be checked by hand.
if let show = ProcessInfo.processInfo.environment["SHOW"].flatMap(Int.init) {
    let lengths = ProcessInfo.processInfo.environment["MOVES"].flatMap(Int.init).map { [$0] } ?? [1, 2, 3]
    for moves in lengths {
        for candidate in candidates.filter({ $0.moves == moves }).prefix(show) { print(Report.describe(candidate)) }
    }
}
