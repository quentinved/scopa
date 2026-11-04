import Foundation

/// The days already given out, carried over as they were written. A day players have seen,
/// or that Android or the server has read, must never change under them, and a change to the
/// bots' play reshuffles every day picked after it. `KEEP=2027-01-01` keeps every day
/// before then, line for line, and keeps their positions out of the days that follow.
struct Keep {
    /// The kept days' lines, as written.
    let lines: [String]
    /// Their positions, as `Position.key` spells them.
    let positions: Set<String>
    /// The first day to pick afresh.
    let from: String?

    static let none = Keep(lines: [], positions: [], from: nil)

    static func read(_ url: URL, before day: String?) throws -> Keep {
        guard let day, let text = try? String(contentsOf: url, encoding: .utf8) else { return .none }
        var lines: [String] = [], positions = Set<String>()
        for line in text.split(separator: "\n") where line.hasPrefix("    {\"day\":") {
            let json = line.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: ","))
            let entry = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
            guard (entry["day"] as! String) < day else { continue }
            lines.append(json)
            positions.insert(key(entry))
        }
        return Keep(lines: lines, positions: positions, from: day)
    }

    private static func key(_ entry: [String: Any]) -> String {
        func list(_ cards: Any?) -> String { (cards as! [String]).sorted().joined(separator: ".") }
        let piles = entry["piles"] as! [[String]]
        let scope = entry["scope"] as! [Int]
        return [list(entry["hand"]), list(entry["hugo"]), list(entry["table"]), list(piles[0]), "\(scope)",
                "\(entry["last"] as? Int ?? -1)"].joined(separator: "|")
    }
}
